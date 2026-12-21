import { common } from '@kit.AbilityKit'
import { display, window } from '@kit.ArkUI'
import { util } from '@kit.ArkTS'
import { fileIo as fs } from '@kit.CoreFileKit'
import { Block, Catalog, Engine, Guide, Move, Settings, blocks } from '../Engine'

const ink = '#164940'
const green = '#13715D'
const muted = '#536B65'
const mint = '#DEF4E9'
const paper = '#F6F8F5'
const intervals = [1,5,10,15,20,25,30,40,45,50,60,75,90,120,150,180]

function clock(seconds: number): string {
  const s = Math.ceil(Math.max(seconds, 0))
  return Math.floor(s / 60).toString().padStart(2, '0') + ':' + (s % 60).toString().padStart(2, '0')
}

@Entry
@Component
struct Index {
  private engine: Engine = new Engine({ items: [], stages: [] }, new Settings(), Date.now())
  private win?: window.Window
  private path: string = ''
  private timer: number = -1
  private mode: string = ''
  private moving: boolean = false
  private templates: Move[] = []
  private choices: SelectOption[] = intervals.map((n: number): SelectOption => { return { value: n + ' 分钟' } })
  @State private notice: string = ''
  @State private ready: boolean = false
  @State private compact: boolean = false
  @State private petPercent: number = 100
  @State private pose: Guide = new Guide()
  @State private lane: Block[] = []
  @State private title: string = ''
  @State private time: string = ''
  @State private detail: string = ''
  @State private duration: number = 0
  @State private later: boolean = false
  @State private paused: boolean = false
  @State private workOnly: boolean = false
  @State private library: boolean = false
  @State private seated: boolean = true
  @State private editing: boolean = false
  @State private customName: string = ''
  @State private tip: string = ''
  @State private lengthText: string = '30'
  @State private selected: number = 0
  @State private formError: string = ''
  @State private planLabel: string = ''
  @State private slots: string[] = []
  @State private moves: Move[] = []
  @State private revision: number = 0

  aboutToAppear(): void {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext
    this.path = ctx.filesDir + '/deskbuddy.json'
    try {
      const bytes = ctx.resourceManager.getRawFileContentSync('catalog.json')
      const catalog = JSON.parse(new util.TextDecoder('utf-8').decodeToString(bytes)) as Catalog
      let cfg = new Settings()
      if (fs.accessSync(this.path)) cfg = JSON.parse(fs.readTextSync(this.path)) as Settings
      this.engine = new Engine(catalog, cfg, Date.now())
      this.engine.save = () => this.save()
      this.templates = this.engine.exercises().filter((m: Move) => !m.template && m.id !== 'pelvic')
      this.petPercent = cfg.percent
      this.workOnly = cfg.workOnly
      this.ready = true
      this.rows()
      this.refresh()
    } catch {
      this.ready = false
      this.notice = '无法加载动作或本地设置。请检查应用安装和存储空间，原文件已保留。'
      return
    }
    window.getLastWindow(ctx).then((win: window.Window) => {
      this.win = win
      this.layout()
    }).catch(() => { this.notice = '系统暂不支持桌宠窗口，可在面板内跟练。' })
  }

  aboutToDisappear(): void {
    clearTimeout(this.timer)
    if (this.ready) this.save()
  }

  onPageHide(): void {
    clearTimeout(this.timer)
    this.rememberPosition()
  }

  onPageShow(): void {
    if (this.ready) this.refresh()
  }

  private rememberPosition(): void {
    if (!this.win || this.mode !== 'pet') return
    const r = this.win.getWindowProperties().windowRect
    this.engine.cfg.x = r.left + Math.round(r.width / 2)
    this.engine.cfg.y = r.top + r.height
    this.save()
  }

  private save(): void {
    const tmp = this.path + '.tmp'
    try {
      const file = fs.openSync(tmp, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY | fs.OpenMode.TRUNC)
      try {
        fs.writeSync(file.fd, JSON.stringify(this.engine.cfg))
      } finally { fs.closeSync(file) }
      fs.renameSync(tmp, this.path)
    } catch {
      this.notice = '保存失败，请检查可用存储空间。'
    }
  }

  private async layout(): Promise<void> {
    const win = this.win
    const next = !this.compact ? 'panel' : this.duration ? 'card' : 'pet'
    if (!win || this.mode === next || this.moving) return
    this.moving = true
    const cfg = this.engine.cfg
    const ui = this.getUIContext()
    const screen = display.getDefaultDisplaySync()
    const size = Math.max(40, Math.round(148 * this.petPercent / 100))
    const width = Math.round(ui.vp2px(next === 'panel' ? 490 : next === 'card' ? 388 : size))
    const height = Math.round(ui.vp2px(next === 'panel' ? 720 : next === 'card' ? 412 : size))
    const small = next !== 'panel'
    try {
      this.rememberPosition()
      win.setWindowDecorVisible(!small)
      win.setWindowTitleButtonVisible(!small, !small, !small)
      win.setWindowBackgroundColor(small ? '#00000000' : paper)
      await win.setWindowLimits({ minWidth: Math.round(ui.vp2px(small ? 40 : 440)),
        minHeight: Math.round(ui.vp2px(small ? 40 : 480)) })
      await win.resize(Math.min(width, screen.width), Math.min(height, screen.height))
      if (small || this.mode !== '') {
        const x = cfg.x < 0 ? screen.width - ui.vp2px(110) : cfg.x
        const y = cfg.y < 0 ? screen.height - ui.vp2px(90) : cfg.y
        await win.moveWindowTo(Math.max(0, Math.round(Math.min(screen.width - width, x - width / 2))),
          Math.max(0, Math.round(Math.min(screen.height - height, y - height))))
      }
      this.mode = next
    } catch {
      this.compact = false
      this.mode = 'panel'
      this.notice = '请将窗口切换为自由窗口后再收起。'
      win.setWindowDecorVisible(true)
      win.setWindowTitleButtonVisible(true, true, true)
      win.setWindowBackgroundColor(paper)
      await win.resize(Math.round(ui.vp2px(490)), Math.round(ui.vp2px(720))).catch(() => {})
    } finally { this.moving = false }
    win.setWindowTopmost(this.compact).catch(() => { this.notice = '当前窗口无法置顶。' })
  }

  private rows(): void {
    const e = this.engine
    this.planLabel = e.cfg.rotation ? '依次轮换 · ' + e.exercises().length + ' 个动作' :
      '已选 ' + e.cfg.plan.length + ' 个动作'
    this.slots = e.slots()
    this.moves = e.exercises().filter((m: Move) => m.seated === this.seated)
      .sort((a: Move, b: Move) => Number(b.id === 'pelvic') - Number(a.id === 'pelvic'))
    this.revision++
  }

  private refresh(): void {
    clearTimeout(this.timer)
    const e = this.engine
    const old = e.active
    const day = e.cfg.day
    e.tick(Date.now())
    if (old !== e.active || day !== e.cfg.day) this.rows()
    this.paused = e.cfg.pauseUntil > e.now
    this.duration = e.active ? e.active.duration : 0
    this.later = e.snoozable()
    this.pose = e.pose()
    if (this.pose.pelvic) this.lane = blocks(e.catalog.stages, this.pose.elapsed)
    const key = e.next()
    if (e.active) {
      this.title = e.active.name
      this.detail = this.pose.hint
      this.time = clock(this.duration - Math.max(0, this.pose.elapsed))
    } else if (this.paused) {
      this.title = '会议模式'
      this.time = clock((e.cfg.pauseUntil - e.now) / 1000)
      this.detail = '提醒已暂停'
    } else if (key) {
      const m = e.planned(key)
      this.title = '下次提醒  ·  ' + m.name
      this.time = clock((e.deadline(key) - e.now) / 1000)
      this.detail = m.tip
    } else {
      this.title = e.quiet() ? '奶龙下班了' : '提醒已关闭'
      this.time = '休息中'
      this.detail = '可在动作库随时试练'
    }
    this.layout()
    this.timer = setTimeout(() => this.refresh(), this.pose.pelvic ? 40 : e.active || e.celebrated > e.now ? 80 : 200)
  }

  private change(action: () => void): void {
    action()
    this.rows()
    this.refresh()
  }

  private add(): void {
    const t = this.templates[this.selected]
    const name = this.customName.trim()
    const seconds = Number(this.lengthText)
    if (!name || this.engine.catalog.items.concat(this.engine.cfg.custom).some((m: Move) => m.name === name) ||
      !Number.isInteger(seconds) || seconds < 5 || seconds > 300) {
      this.formError = '名称不能为空或重复，时长须为 5–300 秒。'
      return
    }
    const m: Move = { id: util.generateRandomUUID(), template: t.id, name, seated: t.seated,
      duration: seconds, tip: this.tip.trim() || t.tip, steps: t.steps, intro: t.intro, period: t.period }
    this.engine.add(m)
    this.seated = m.seated
    this.editing = false
    this.rows()
  }

  @Builder
  pet(side: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      Image($rawfile(this.pose.clip + '.png')).objectFit(ImageFit.Fill).draggable(false)
        .width(side * 6).height(side * 4)
        .position({ x: -side * (this.pose.frame % 6), y: -side * Math.floor(this.pose.frame / 6) })
    }.width(side).height(side).clip(true).accessibilityText('奶龙示范')
  }

  @Builder
  button(label: string, primary: boolean, action: () => void) {
    Button(label).height(32).fontSize(13).fontColor(primary ? Color.White : ink)
      .backgroundColor(primary ? green : mint).padding({ left: 12, right: 12 }).onClick(action)
  }

  @Builder
  beats() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack({ alignContent: Alignment.TopStart }) {
        ForEach(this.lane, (b: Block) => {
          Column() {
            Divider().color(Color.White).strokeWidth(2).width(50).margin({ bottom: 3 })
          }.justifyContent(FlexAlign.End).height(b.height).width(64).borderRadius(5)
            .backgroundColor(b.color).position({ x: 12, y: b.top })
        }, (b: Block) => b.top.toString() + b.color)
      }.width(88).height(72).clip(true)
      Divider().color(this.pose.lifting ? this.pose.accent : muted).width(80).strokeWidth(3).position({ x: 4, y: 71 })
    }.width(88).height(82).backgroundColor(paper).borderRadius(10)
  }

  @Builder
  guideCard() {
    Column({ space: 9 }) {
      Row({ space: 10 }) {
        Text(this.title).fontSize(17).fontWeight(FontWeight.Bold).fontColor(ink).layoutWeight(1)
        Text(this.time).fontSize(19).fontColor(ink).fontWeight(FontWeight.Bold)
        this.button('跳过', false, () => this.change(() => this.engine.finish('skip')))
      }.width('100%')
      Row({ space: 8 }) {
        ForEach(this.pose.steps, (s: string, i: number) => {
          Text((this.pose.step === i ? '● ' : '') + s).fontSize(13)
            .fontColor(this.pose.step === i ? this.pose.accent : muted)
        }, (s: string) => s)
      }.width('100%')
      Row({ space: 10 }) {
        Column({ space: 5 }) {
          Row({ space: 6 }) {
            Text(this.pose.cue).fontSize(18).fontWeight(FontWeight.Bold).fontColor(this.pose.accent)
            Blank()
            Text(this.pose.counter).fontSize(13).fontColor(this.pose.accent)
          }.width('100%')
          if (this.pose.pelvic) {
            Text('方块触线上提，消失放松').fontSize(13).fontColor(ink)
          }
          Text(this.detail).fontSize(13).fontColor(muted).lineHeight(18)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        if (this.pose.pelvic) { this.beats() }
      }.width('100%').height(94)
      Progress({ value: Math.max(0, this.pose.elapsed), total: Math.max(1, this.duration), type: ProgressType.Linear })
        .color(this.pose.accent).backgroundColor(mint).width('100%')
      Row() {
        if (this.later) { this.button('5 分钟后', false, () => this.change(() => this.engine.finish('later'))) }
        Blank()
        if (this.pose.elapsed >= 0) { this.button('✓ 完成', true, () => this.change(() => this.engine.finish('done'))) }
      }.width('100%').height(32)
    }.width('100%').padding(14).backgroundColor(Color.White).borderRadius(16)
  }

  @Builder
  planRow(id: string, m: Move) {
    Row({ space: 6 }) {
      Column({ space: 4 }) {
        Text(m.name).fontColor(ink).fontSize(15).fontWeight(FontWeight.Medium)
        Text(m.duration + ' 秒 · 今日 ' + this.engine.count(id) + ' 次').fontSize(12).fontColor(muted)
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Select(this.choices).selected(intervals.indexOf(this.engine.minutes(id))).value(this.engine.minutes(id) + ' 分钟')
        .font({ size: 13 }).onSelect((i: number) => {
          this.change(() => this.engine.change(id, intervals[i], this.engine.enabled(id)))
        })
      this.button('试练', false, () => this.change(() => this.engine.play(m)))
      Toggle({ type: ToggleType.Switch, isOn: this.engine.enabled(id) }).selectedColor(green).accessibilityText(m.name + '提醒')
        .onChange((on: boolean) => this.change(() => this.engine.change(id, this.engine.minutes(id), on)))
      if (this.engine.cfg.plan.includes(id)) {
        this.button('移出', false, () => this.change(() => this.engine.choose(id)))
      }
    }.width('100%').backgroundColor(Color.White).padding(12).borderRadius(14)
  }

  @Builder
  plan() {
    Row() {
      Text(this.planLabel).fontSize(14).fontColor(muted)
      Blank()
      if (this.slots.length === 2) {
        this.button('恢复轮换', false, () => this.change(() => {
          this.engine.cfg.rotation = true
          this.engine.schedule('all')
          this.save()
        }))
      }
      this.button('＋ 从动作库添加', true, () => { this.library = true })
    }.width('100%')
    ForEach(this.slots, (id: string) => {
      this.planRow(id, this.engine.planned(id))
    }, (id: string) => id + this.revision)
    Column({ space: 10 }) {
      Row() {
        Text('待机奶龙').fontSize(14).fontColor(ink)
        Slider({ value: this.petPercent, min: 25, max: 100, step: 5 }).layoutWeight(1).selectedColor(green)
          .onChange((v: number, mode: SliderChangeMode) => {
            this.petPercent = v
            this.engine.cfg.percent = v
            if (mode !== SliderChangeMode.Moving) this.save()
          })
        Text(this.petPercent + '%').width(44).fontSize(14).fontColor(ink)
      }.width('100%')
      Row() {
        Text('仅工作日 09:00–18:00 提醒').fontSize(14).fontColor(ink)
        Blank()
        Toggle({ type: ToggleType.Switch, isOn: this.workOnly }).selectedColor(green).onChange((on: boolean) => {
          this.workOnly = on
          const old = this.engine.quiet()
          this.engine.cfg.workOnly = on
          if (old !== this.engine.quiet()) this.engine.reset()
          this.save()
          this.refresh()
        })
      }.width('100%')
    }.width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
    Text('收起后拖动奶龙换位置，点击返回。请保持窗口可见以便按时提醒。')
      .fontColor(muted).fontSize(12).width('100%')
  }

  @Builder
  form() {
    Column({ space: 10 }) {
      TextInput({ placeholder: '动作名称', text: this.customName }).maxLength(10)
        .onChange((v: string) => { this.customName = v })
      Row() {
        Text('奶龙示范').fontColor(ink)
        Blank()
        Select(this.templates.map((m: Move): SelectOption => { return { value: m.name } }))
          .selected(this.selected).value(this.templates[this.selected].name)
          .onSelect((i: number) => { this.selected = i })
      }.width('100%')
      TextInput({ placeholder: '提示（可选）', text: this.tip }).maxLength(30).onChange((v: string) => { this.tip = v })
      Row({ space: 10 }) {
        Text('时长（秒）').fontColor(ink)
        TextInput({ text: this.lengthText }).type(InputType.Number).maxLength(3).layoutWeight(1)
          .onChange((v: string) => { this.lengthText = v })
      }.width('100%')
      if (this.formError) { Text(this.formError).fontColor('#994010').fontSize(13) }
      Row({ space: 8 }) {
        this.button('取消', false, () => { this.editing = false })
        this.button('添加到动作库', true, () => this.add())
      }
    }.width('100%').padding(14).backgroundColor(Color.White).borderRadius(14)
  }

  @Builder
  libraryPage() {
    Row({ space: 6 }) {
      this.button('坐姿练习', this.seated, () => { this.seated = true; this.rows() })
      this.button('站姿练习', !this.seated, () => { this.seated = false; this.rows() })
      Blank()
      this.button('＋ 自建动作', false, () => {
        this.customName = this.tip = this.formError = ''
        this.lengthText = '30'
        this.selected = this.templates.findIndex((m: Move) => m.seated === this.seated)
        this.editing = true
      })
    }.width('100%')
    Text('加入第一个动作后，只提醒所选动作。点「已加入」可移出计划。').width('100%').fontColor(muted).fontSize(12)
    ForEach(this.moves, (m: Move) => {
      Row({ space: 6 }) {
        Column({ space: 4 }) {
          Text(m.name + '  ·  ' + m.duration + ' 秒').fontSize(15).fontColor(ink).fontWeight(FontWeight.Medium)
          Text(m.tip).fontSize(12).fontColor(muted).lineHeight(17)
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        this.button('试练', false, () => this.change(() => this.engine.play(m)))
        this.button(this.engine.cfg.plan.includes(m.id) ? '已加入' : '加入计划',
          !this.engine.cfg.plan.includes(m.id), () => this.change(() => this.engine.choose(m.id)))
        if (m.template) {
          this.button('删除', false, () => {
            this.getUIContext().showAlertDialog({
              message: '从动作库和计划中删除「' + m.name + '」？',
              primaryButton: { value: '取消', action: () => {} },
              secondaryButton: { value: '删除', action: () => this.change(() => this.engine.remove(m.id)) }
            })
          })
        }
      }.width('100%').padding(12).backgroundColor(Color.White).borderRadius(14)
    }, (m: Move) => m.id + this.revision)
  }

  @Builder
  panel() {
    Column({ space: 10 }) {
      if (this.notice) { Text(this.notice).fontColor('#994010').fontSize(13) }
      Row({ space: 8 }) {
        Column({ space: 4 }) {
          Text(this.title).fontWeight(FontWeight.Medium).fontSize(16).fontColor(ink)
          Text(this.time).fontWeight(FontWeight.Bold).fontSize(36).fontColor(ink)
          if (!this.duration) { Text(this.detail).fontSize(13).fontColor(muted).maxLines(2) }
          this.button('收起为桌宠', true, () => {
            if (this.win) { this.compact = true; this.layout() }
          })
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        this.pet(128)
      }.padding(14).width('100%').backgroundColor(mint).borderRadius(18)
      if (this.duration > 0) { this.guideCard() }
      Row({ space: 6 }) {
        this.button('提醒计划', !this.library, () => { this.library = false; this.editing = false })
        this.button('动作库', this.library, () => { this.library = true; this.editing = false })
        Blank()
        this.button(this.paused ? '恢复提醒' : '暂停 1 小时', false, () => {
          this.engine.cfg.pauseUntil = this.paused ? 0 : Date.now() + 3600000
          this.engine.reset()
          this.save()
          this.refresh()
        })
      }.width('100%')
      Scroll() {
        Column({ space: 8 }) {
          if (this.editing) { this.form() }
          else if (this.library) { this.libraryPage() }
          else { this.plan() }
        }.width('100%')
      }.layoutWeight(1).width('100%').align(Alignment.Top)
    }.width('100%').height('100%').padding(14).backgroundColor(paper)
  }

  build() {
    if (!this.ready) {
      Text(this.notice).padding(16).fontColor(ink)
    } else if (this.compact) {
      Column() {
        if (this.duration > 0) { this.guideCard() }
        Stack() {
          this.pet(this.duration ? 148 : Math.round(148 * this.petPercent / 100))
        }.accessibilityText('打开工位搭子').onClick(() => { this.compact = false; this.layout() })
          .gesture(PanGesture().onActionStart(() => {
            this.win?.startMoving().catch(() => { this.notice = '系统暂不支持拖动窗口。' })
          }))
      }.width('100%').height('100%').justifyContent(FlexAlign.Center)
    } else {
      this.panel()
    }
  }
}
