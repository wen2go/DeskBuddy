export interface Move {
  id: string
  template?: string
  name: string
  tip: string
  duration: number
  seated: boolean
  steps: string[]
  period: number
  intro: number
}
export interface Phase {
  id: string
  name: string
  first: number
  count: number
  period: number
  hold: number
  color: string
  cue: string
  hint: string
}
export interface Catalog {
  items: Move[]
  stages: Phase[]
}

export class Settings {
  custom: Move[] = []
  rotation = true
  plan: string[] = []
  minutes: Record<string, number> = { drink: 50, stand: 60 }
  off: string[] = []
  counts: Record<string, number> = {}
  day = ''
  workOnly = false
  percent = 100
  index = 0
  pauseUntil = 0
  x = -1
  y = -1
}

export class Guide {
  clip = 'idle'
  frame = 0
  cue = ''
  counter = ''
  hint = ''
  steps: string[] = []
  step = -1
  lifting = false
  elapsed = 0
  accent = '#13715D'
  pelvic = false
}

export function guide(catalog: Catalog, move: Move, seconds: number): Guide {
  const g = new Guide()
  g.elapsed = seconds
  g.clip = move.template || move.id
  g.steps = move.id === 'pelvic' ? catalog.stages.map(p => p.name + ' ' + p.count + ' 次') : move.steps
  g.hint = move.tip
  g.pelvic = move.id === 'pelvic' && seconds < move.duration
  if (seconds < 0) {
    g.clip = 'yawn'
    g.frame = Math.max(0, Math.floor((seconds + 3) * 8))
    g.cue = '准备开始'
    g.counter = Math.ceil(-seconds) + ' 秒'
  } else if (move.id === 'pelvic') {
    if (seconds >= move.duration) {
      g.clip = 'idle'
      g.cue = '跟练结束'
      g.counter = '50 / 50 次'
      g.hint = '点「完成」记录本次跟练。'
      return g
    }
    g.step = catalog.stages.findIndex(p => seconds < p.first + p.count * p.period)
    const p = catalog.stages[g.step]
    const prior = catalog.stages.slice(0, g.step).reduce((n, stage) => n + stage.count, 0)
    const elapsed = seconds - p.first
    const n = elapsed < 0 ? -1 : Math.floor((elapsed + 1e-7) / p.period)
    const position = elapsed - n * p.period
    g.lifting = n >= 0 && position + 1e-7 < p.hold
    g.clip = p.id
    g.frame = n < 0 ? 0 : Math.max(0, Math.floor(position * 24 / p.period))
    g.cue = n < 0 ? '准备' + p.name : g.lifting ? p.cue : '充分放松'
    g.counter = (prior + n + 1) + ' / 50 次'
    g.accent = p.color
    g.hint = p.hint
  } else if (move.steps.length === 3) {
    const edge = Math.min(2, move.duration / 3)
    g.step = seconds < edge ? 0 : seconds < move.duration - edge ? 1 : 2
    g.counter = '第 ' + (g.step + 1) + ' / 3 步'
    g.cue = move.steps[g.step]
    g.frame = !move.intro ? Math.floor(seconds * 24 / move.period + 1e-7) % 24 :
      seconds < move.intro ? Math.floor(seconds * 6 / move.intro) :
      6 + Math.floor((seconds - move.intro) * 18 / move.period + 1e-7) % 18
  } else {
    const cycles = Math.max(1, Math.round(move.duration / move.period))
    const progress = seconds * cycles / move.duration
    const rounds = g.clip === 'march' ? 3 : 1
    const beat = Math.floor(progress * rounds * 2)
    g.step = beat % 2
    g.cue = move.steps[g.step]
    g.frame = Math.floor((progress % 1) * 24)
    g.counter = '第 ' + (Math.floor(beat / 2) + 1) + ' / ' + (cycles * rounds) + ' 轮'
  }
  return g
}

export class Engine {
  catalog: Catalog
  cfg: Settings
  due = new Map<string, number>()
  retry = new Map<string, Move>()
  active?: Move
  slot = ''
  start = 0
  available = 0
  celebrated = 0
  now: number
  save: () => void = () => {}
  constructor(catalog: Catalog, cfg: Settings, clock: number) {
    this.catalog = catalog
    this.cfg = cfg
    this.now = clock
    cfg.plan = cfg.plan.filter(id => this.exercises().some(m => m.id === id))
    this.reset()
    this.tick(clock)
  }
  exercises(): Move[] {
    return this.cfg.custom.concat(this.catalog.items.filter(m => m.id !== 'drink' && m.id !== 'stand'))
  }
  slots(): string[] {
    return (this.cfg.rotation ? ['all'] : this.cfg.plan).concat(['drink','stand'])
  }
  minutes(id: string): number { return this.cfg.minutes[id] || 45 }
  enabled(id: string): boolean { return !this.cfg.off.includes(id) }
  count(id: string): number {
    if (id === 'all') return this.exercises().reduce((v, m) => v + this.count(m.id), 0)
    return this.cfg.counts[id] || 0
  }
  quiet(): boolean {
    const t = new Date(this.now)
    return this.cfg.pauseUntil > this.now || (this.cfg.workOnly &&
      (t.getDay() === 0 || t.getDay() === 6 || t.getHours() < 9 || t.getHours() >= 18))
  }
  planned(id: string): Move {
    const queued = this.retry.get(id)
    if (queued) return queued
    if (id !== 'all') return this.catalog.items.concat(this.cfg.custom).find(m => m.id === id)!
    const moves = this.exercises()
    return moves[this.cfg.index % moves.length]
  }
  next(): string {
    if (this.quiet()) return ''
    return this.slots().filter(id => this.due.has(id)).sort((a,b) => this.due.get(a)! - this.due.get(b)!)[0] || ''
  }
  deadline(id: string): number { return Math.max(this.due.get(id) || 0, this.available) }
  snoozable(): boolean {
    return !!this.active && !!this.slot && this.enabled(this.slot) && !this.quiet() &&
      this.now - this.start < this.active.duration * 1000
  }
  reset(): void {
    this.active = undefined
    this.slot = ''
    this.available = this.celebrated = 0
    this.retry.clear()
    this.due.clear()
    this.slots().forEach(id => this.schedule(id))
  }
  schedule(id: string): void {
    this.retry.delete(id)
    if (this.enabled(id)) this.due.set(id, this.now + this.minutes(id) * 60000)
    else this.due.delete(id)
  }
  change(id: string, minutes: number, enabled: boolean): void {
    this.cfg.minutes[id] = Math.min(180, Math.max(1, minutes))
    this.cfg.off = this.cfg.off.filter(k => k !== id)
    if (!enabled) this.cfg.off.push(id)
    if (!enabled && this.slot === id) { this.active = undefined; this.slot = '' }
    if (this.slot !== id) this.schedule(id)
    this.save()
  }
  choose(id: string): void {
    if (this.cfg.rotation) {
      this.cfg.rotation = false
      this.due.delete('all')
      this.retry.delete('all')
      if (this.slot === 'all') this.slot = ''
    }
    if (this.cfg.plan.includes(id)) {
      this.cfg.plan = this.cfg.plan.filter(k => k !== id)
      this.cfg.off = this.cfg.off.filter(k => k !== id)
      delete this.cfg.minutes[id]
      this.due.delete(id)
      this.retry.delete(id)
      if (this.slot === id) { this.active = undefined; this.slot = '' }
    } else {
      this.cfg.plan.unshift(id)
      if (!this.cfg.minutes[id]) this.cfg.minutes[id] = this.minutes('all')
      if (this.active?.id === id) this.slot = id
      else this.schedule(id)
    }
    this.save()
  }
  add(m: Move): void {
    this.cfg.custom.unshift(m)
    this.cfg.index++
    this.save()
  }
  remove(id: string): void {
    const i = this.cfg.custom.findIndex(m => m.id === id)
    if (i < 0) return
    if (this.active?.id === id) this.finish('skip')
    if (this.retry.get('all')?.id === id) this.schedule('all')
    if (this.cfg.plan.includes(id)) this.choose(id)
    if (i < this.cfg.index) this.cfg.index--
    this.cfg.custom.splice(i, 1)
    this.cfg.index %= this.exercises().length
    this.cfg.off = this.cfg.off.filter(m => m !== id)
    delete this.cfg.minutes[id]
    delete this.cfg.counts[id]
    this.save()
  }
  play(m: Move, start?: number): void {
    if (this.active) this.finish('skip')
    const direct = m.id === 'drink' || m.id === 'stand'
    this.start = start ?? (this.now + (direct ? 0 : 3000))
    this.active = m
    this.celebrated = 0
    this.slot = direct ? m.id : this.cfg.rotation ? 'all' : this.cfg.plan.includes(m.id) ? m.id : ''
    if (this.slot === 'all' && !this.retry.has('all')) {
      const list = this.exercises()
      this.cfg.index = (list.findIndex(a => a.id === m.id) + 1) % list.length
      this.save()
    }
    this.retry.delete(this.slot)
    this.due.delete(this.slot)
  }
  finish(result: string): void {
    const m = this.active
    if (!m) return
    const id = this.slot
    this.active = undefined
    this.slot = ''
    this.available = this.now + (this.slots().some(k => this.enabled(k) && this.minutes(k) === 1) ? 15000 : 90000)
    if (result === 'done') {
      this.cfg.counts[m.id] = this.count(m.id) + 1
      this.celebrated = this.now + 3000
      this.save()
    }
    if (!id || !this.slots().includes(id)) return
    this.schedule(id)
    if (result === 'later' && this.enabled(id)) {
      this.retry.set(id, m)
      this.due.set(id, this.now + 300000)
    }
  }
  tick(clock: number): void {
    const quiet = this.quiet()
    const gap = clock - this.now
    this.now = clock
    const day = new Date(clock).toDateString()
    if (this.cfg.day !== day) { this.cfg.day = day; this.cfg.counts = {}; this.save() }
    const next = this.next()
    if (quiet !== this.quiet() || gap < -1000 ||
      (gap > 90000 && (this.active || (next && clock > this.deadline(next) + 90000)))) {
      this.reset()
      return
    }
    if (this.active) {
      if (clock - this.start >= this.active.duration * 1000 + (this.active.id === 'pelvic' ? 4000 : 0)) this.finish('skip')
    } else if (next && clock >= this.deadline(next) - (next === 'drink' ? 0 : 3000)) {
      this.play(this.planned(next), this.deadline(next))
    }
  }
  pose(): Guide {
    if (this.active) return guide(this.catalog, this.active, (this.now - this.start) / 1000)
    const g = new Guide()
    if (this.celebrated > this.now) {
      g.clip = 'done'
      g.frame = Math.floor((3000 - this.celebrated + this.now) * 8 / 1000)
    } else g.frame = Math.floor(this.now / 200) % 24
    return g
  }
}

export interface Block {
  top: number
  height: number
  color: string
}

export function blocks(stages: Phase[], time: number): Block[] {
  const visible: Block[] = []
  for (const p of stages) {
    for (let i = 0; i < p.count; i++) {
      const bottom = 72 - (p.first + i * p.period - time) * 32
      if (bottom <= 0) break
      const height = p.hold * 32
      if (bottom - height < 72) visible.push({ top: bottom - height, height, color: p.color })
    }
  }
  return visible
}
