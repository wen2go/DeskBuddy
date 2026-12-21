import assert from 'node:assert/strict'
import { readFileSync, existsSync } from 'node:fs'
import { Settings, Engine, guide, blocks } from '../HarmonyOS/entry/src/main/ets/Engine.ts'

const raw = new URL('../HarmonyOS/entry/src/main/resources/rawfile/', import.meta.url)
const catalog = JSON.parse(readFileSync(new URL('catalog.json', raw)))
const time = new Date(2026,11,21,10).getTime()
const e = new Engine(catalog, new Settings(), time)
const pelvic = e.planned('pelvic')
assert.equal(e.exercises().length, 20)
assert.deepEqual(e.slots().map(k => e.minutes(k)), [45,50,60])
e.tick(time + 2697000)
assert.equal(e.active.id, 'reach')
assert.equal(e.pose().clip, 'yawn')
e.finish('later')
e.tick(time + 2997000)
assert.equal(e.active.id, 'reach')
e.finish('done')
assert.equal(e.count('all'), 1)
e.choose(pelvic.id)
e.change(pelvic.id, 1, true)
assert(!e.due.has('all'))
e.play(pelvic)
e.tick(e.start)
e.tick(e.start + 90000)
assert(!e.snoozable())
assert.equal(e.pose().cue, '跟练结束')
e.tick(e.start + 94000)
assert(!e.active)
e.choose('pelvic')
assert.deepEqual(e.slots(), ['drink','stand'])
const next = e.planned('all')
const custom = {...e.exercises()[0], template:'reach', id:'test'}
e.add(custom)
assert.equal(e.planned('all'), next)
e.choose(custom.id)
e.play(custom)
e.tick(e.start)
assert.equal(e.pose().clip, 'reach')
e.remove(custom.id)
assert(!e.active && !e.due.has(custom.id) && !e.cfg.custom.length)
assert.equal(e.planned('all'), next)
e.reset()
e.change('drink', 1, true)
e.change('stand', 1, true)
e.tick(e.due.get('drink'))
assert.equal(e.active.id, 'drink')
e.finish('done')
e.tick(e.now + 11000)
assert(!e.active)
e.tick(e.now + 1000)
assert.equal(e.active.id, 'stand')
assert.equal(e.pose().clip, 'yawn')
e.finish('done')
e.cfg.pauseUntil = e.now + 3600000
e.reset()
assert(!e.next())
e.tick(e.cfg.pauseUntil)
assert.equal(e.deadline('drink'), e.now + 60000)
e.cfg.workOnly = true
e.tick(time + 9 * 3600000)
assert(e.quiet() && !e.next())
let lifts = 0, lifting = false
const clips = new Set(['idle','done'])
for (const m of catalog.items) {
  for (let tick = -300; tick < m.duration * 100; tick++) {
    const g = guide(catalog, m, tick/100)
    clips.add(g.clip)
    assert(g.frame >= 0 && g.frame < 24 && g.step < g.steps.length, m.id)
    if (g.pelvic && tick >= 0) {
      if (g.lifting && !lifting) lifts++
      lifting = g.lifting
      assert.equal(g.counter, lifts + ' / 50 次')
      const visible = blocks(catalog.stages, tick/100)
      assert.equal(visible.some(b => b.top + b.height >= 72 - 1e-6 && b.top < 72 - 1e-6), lifting)
    }
  }
}
for (const clip of clips) assert(existsSync(new URL(clip + '.png', raw)), clip)
assert.equal(lifts, 50)
assert.equal(clips.size, 27)
console.log('HarmonyOS engine PASS, 27 clips, 50 lifts and block crossings, all 22 moves.')
