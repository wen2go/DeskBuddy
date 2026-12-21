using System;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Shapes;

namespace DeskBuddy {
    partial class Desktop {
        static Brush Ink(string hex) {
            var b=new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex)); b.Freeze(); return b;
        }
        static readonly Brush green=Ink("#13715D"), forest=Ink("#164940"), muted=Ink("#536B65"),
            mint=Ink("#DEF4E9"), paper=Ink("#F6F8F5"), orange=Ink("#AC5017");
        static TextBlock Text(string s,double size=14, bool bold=false) => new TextBlock {
            Text=s, FontSize=size, FontWeight=bold?FontWeights.SemiBold:FontWeights.Normal, Foreground=bold?forest:muted,
            VerticalAlignment=VerticalAlignment.Center, TextWrapping=TextWrapping.Wrap, Margin=new Thickness(2,3,2,3)
        };
        static StackPanel Stack(params UIElement[] items) {
            var p=new StackPanel(); foreach (var item in items) p.Children.Add(item); return p;
        }
        static DockPanel Row(UIElement left,params UIElement[] right) {
            var p=new DockPanel();
            foreach(var item in right.Reverse()) { DockPanel.SetDock(item,Dock.Right); p.Children.Add(item); }
            p.Children.Add(left); return p;
        }
        static Border Box(UIElement body, Brush bg=null,int pad=12) => new Border {
            Background=bg??Brushes.White, CornerRadius=new CornerRadius(14), Padding=new Thickness(pad),
            Margin=new Thickness(0,4,0,4), Child=body
        };
        static Button Button(string title,Action action,bool primary=false) {
            var b=new Button { Content=title, Margin=new Thickness(3), Padding=new Thickness(10,6,10,6),
                VerticalAlignment=VerticalAlignment.Center,Background=primary?green:mint,Foreground=primary?Brushes.White:forest,
                BorderThickness=new Thickness(0),Cursor=System.Windows.Input.Cursors.Hand,FontSize=13,MinHeight=30 };
            b.Click+=(s,e)=>action();
            return b;
        }
        static CheckBox Toggle(string label,bool value,Action<bool> change) {
            var c=new CheckBox {Content=label,IsChecked=value,Foreground=forest,VerticalContentAlignment=VerticalAlignment.Center,
                VerticalAlignment=VerticalAlignment.Center,Margin=new Thickness(6,6,0,6)};
            c.Click+=(s,e)=>change(c.IsChecked==true); return c;
        }
        static ComboBox Select<T>(T[] choices,T selected,Action<T> change) {
            var c=new ComboBox {ItemsSource=choices,SelectedItem=selected, VerticalAlignment=VerticalAlignment.Center,
                FontSize=13, Padding=new Thickness(6),Margin=new Thickness(3), MinHeight=27};
            c.SelectionChanged+=(s,e)=>{ if(c.SelectedIndex>=0) change((T)c.SelectedItem); }; return c;
        }
        static string Time(double seconds) {
            int t=Math.Max(0,(int)Math.Ceiling(seconds));return (t/60).ToString("00")+":"+(t%60).ToString("00");
        }

        Window panel;
        readonly StackPanel list=Stack();
        readonly TextBlock caption=Text("",14,true),clock=Text("",36,true),detail=Text("",13);
        readonly BeatLane panelLane=new BeatLane(), cardLane=new BeatLane();
        readonly ScrollViewer scroll=new ScrollViewer { VerticalScrollBarVisibility=ScrollBarVisibility.Auto };
        Border page;
        bool library,seated=true;
        void ShowPanel() {
            if(!panel.IsVisible) panel.Show();
            panel.WindowState=WindowState.Normal; panel.Activate(); Rebuild(); Refresh();
        }
        void InitPanel() {
            panel=new Window { Title="工位搭子", Width=504,Height=718,MinWidth=478,MinHeight=540,Background=paper,
                WindowStartupLocation=WindowStartupLocation.CenterScreen };
            MainWindow=panel;
            panel.Closing+=(s,e)=>{ e.Cancel=true; panel.Hide(); };
            mascot.Width=mascot.Height=128;
            var head=Box(Row(Stack(caption,clock,detail),panelLane,mascot),mint,16);
            scroll.Content=list;
            var root=new DockPanel { Margin=new Thickness(17,9,17,10) };
            DockPanel.SetDock(head,Dock.Top); root.Children.Add(head);
            page=new Border(); DockPanel.SetDock(page,Dock.Top); root.Children.Add(page);
            var foot=Row(Text("拖动奶龙换位置 · 右键打开菜单",12),Button("退出搭子",()=>Shutdown()));
            DockPanel.SetDock(foot,Dock.Bottom); root.Children.Add(foot); root.Children.Add(scroll);
            panel.Content=root;
        }
        void UpdateHeader(Guide g) {
            string title,value,message;
            if(g!=null) {
                title=engine.active.name; value=g.t<0?g.counter:Time(engine.active.duration-g.t); message=g.cue+"  ·  "+g.counter;
            } else if(engine.Paused) {
                title="会议模式"; value=Time((cfg.pauseUntil-engine.now).TotalSeconds); message="提醒已暂停";
            } else if(engine.Next!=null) {
                var key=engine.Next;
                var m=engine.Planned(key);
                title="下次提醒  ·  "+m.name; value=Time((engine.Deadline(key)-engine.now).TotalSeconds);
                message=Summary(m);
            } else { title=engine.Quiet?"奶龙下班了":"提醒已关闭";value="休息中";message="可在动作库随时试练"; }
            if(caption.Text!=title) caption.Text=title;
            if(clock.Text!=value) clock.Text=value;
            if(detail.Text!=message) detail.Text=message;
            panelLane.Show(engine,g);
        }
        static string Summary(Move m) => (m.id=="pelvic"?"坐姿 · 50 次":m.id=="stand"?"站立":m.id=="drink"?"喝水":m.seated?"坐姿":"站姿")+" · "+m.duration+" 秒";
        void Rebuild() {
            if(!panel.IsVisible)return;
            var nav=Row(Text(""), Button("提醒计划",()=>Switch(false),!library),Button("动作库",()=>Switch(true),library),
                Button(engine.Paused?"恢复提醒":"暂停 1 小时",()=>Change(engine.Pause)));
            nav.LastChildFill=false;
            DockPanel.SetDock(nav.Children[2],Dock.Left); DockPanel.SetDock(nav.Children[1],Dock.Left);
            list.Children.Clear();
            if(library) {
                page.Child=Stack(nav,Row(Text(""),Button("坐姿练习",()=>{seated=true;Switch(true);},seated),
                    Button("站姿练习",()=>{seated=false;Switch(true);},!seated),Button("＋ 自建动作",AddMove)),
                    Text(cfg.plan==null?"加入第一个动作后，只提醒选中的动作。":"已选 "+cfg.plan.Count+" 个动作，点「已加入」移出计划。",12));
                foreach(var m in engine.Exercises.Where(m=>m.seated==seated).OrderByDescending(m=>m.id=="pelvic")) {
                    bool selected=cfg.plan?.Contains(m.id)==true;
                    var row=Row(Stack(Text(m.name+"  ·  "+m.duration+" 秒",15,true),Text(m.tip,12)),
                        Button("▶",()=>Change(()=>engine.Start(m))),Button(selected?"已加入":"加入计划",()=>Change(()=>engine.Choose(m,!selected)),!selected));
                    if(m.template!=null) row=Row(row,Button("删除",()=>{
                        if(MessageBox.Show("从动作库和计划删除「"+m.name+"」？","删除自建动作",MessageBoxButton.YesNo)==MessageBoxResult.Yes)
                            Change(()=>engine.Remove(m));
                    }));
                    list.Children.Add(Box(row));
                }
            } else {
                page.Child=Stack(nav,Row(Text(cfg.plan==null?"依次轮换 · "+engine.Exercises.Count()+" 个动作":"已选 "+cfg.plan.Count+" 个动作",13),
                    Button("＋ 从动作库添加",()=>Switch(true),true)));
                if(cfg.plan?.Count==0) list.Children.Add(Button("恢复轮换",()=>Change(engine.Restore)));
                foreach(string key in engine.Slots) {
                    var move=engine.Planned(key);
                    var select=Select(new[]{1,5,10,15,20,25,30,40,45,50,60,75,90,120,150,180}.Select(n=>n+" 分钟").ToArray(),
                        engine.Minutes(key)+" 分钟",s=>Change(()=>engine.ChangeSchedule(key,int.Parse(s.Split(' ')[0]),engine.Enabled(key))));
                    var line=Row(Stack(Text(move.name,15,true),Text(Summary(move)+" · 今日 "+engine.Count(key)+" 次",12)),
                        select,Button("▶",()=>Change(()=>engine.Start(move))),Toggle("启用",engine.Enabled(key),v=>Change(()=>engine.ChangeSchedule(key,engine.Minutes(key),v))));
                    if (cfg.plan?.Contains(key)==true) line=Row(line,Button("−",()=>Change(()=>engine.Choose(move,false))));
                    list.Children.Add(Box(line));
                }
                var scale=new Slider { Minimum=25,Maximum=100,Value=cfg.percent,TickFrequency=5,IsSnapToTickEnabled=true,Width=155,VerticalAlignment=VerticalAlignment.Center };
                var value=Text(cfg.percent+"%");
                scale.ValueChanged+=(s,e)=> { cfg.percent=(int)scale.Value;value.Text=cfg.percent+"%";Save();Refresh(); };
                list.Children.Add(Box(Stack(Toggle("仅在工作日 09:00–18:00 提醒",cfg.workOnly,v=>Change(()=>engine.SetWork(v))),
                    Row(Text("待机奶龙",14,true),scale,value,Toggle("显示",!cfg.hidden,v=>Change(()=>cfg.hidden=!v))))));
            }
        }
        void Switch(bool tab) { library=tab; scroll.ScrollToTop(); Rebuild(); }
        void AddMove() {
            var templates=engine.catalog.items.Where(m=>m.id!="pelvic" && m.id!="drink" && m.id!="stand").ToArray();
            var window=new Window { Title="自建动作",Width=365,SizeToContent=SizeToContent.Height,Owner=panel,
                WindowStartupLocation=WindowStartupLocation.CenterOwner,Background=paper,ResizeMode=ResizeMode.NoResize };
            var name=new TextBox {MaxLength=10,Padding=new Thickness(7)};
            var tip=new TextBox { MaxLength=30,Padding=new Thickness(7) };
            var duration=new TextBox { Text="30",MaxLength=3,Padding=new Thickness(7) };
            var template=Select(templates.Select(m=>m.name).ToArray(),templates.First(m=>m.seated==seated).name,s=>{});
            var error=Text("",12); error.Foreground=orange;
            var save=Button("添加到动作库",()=>{
                if(string.IsNullOrWhiteSpace(name.Text)||engine.catalog.items.Concat(cfg.custom).Any(item=>item.name==name.Text.Trim())||
                   !int.TryParse(duration.Text,out int len)||len<5||len>300) {error.Text="名称不能为空或重复，时长须为 5–300 秒。";return;}
                Move t=templates[template.SelectedIndex];
                var m=new Move {id=Guid.NewGuid().ToString("N"),template=t.id,name=name.Text.Trim(),seated=t.seated,
                    tip=string.IsNullOrWhiteSpace(tip.Text)?t.tip:tip.Text.Trim(),duration=len,period=t.period,intro=t.intro,steps=t.steps};
                engine.Add(m); seated=m.seated; window.Close(); Switch(true);
            },true);
            window.Content=Box(Stack(Text("动作名称",14,true),name,Text("奶龙示范"),template,Text("提示（可选）"),tip,Text("时长（秒）"),duration,error,save),paper,20);
            window.ShowDialog();
        }

        readonly TextBlock cardTitle=Text("",16,true),remaining=Text("",14,true),stepText=Text("",12,true),
            cue=Text("",18,true),counter=Text("",14,true),hint=Text("",12);
        readonly Border progress=new Border{Height=5,CornerRadius=new CornerRadius(3),HorizontalAlignment=HorizontalAlignment.Left};
        Button later,done;
        void InitCard() {
            bubble.Width=365; bubble.Height=255;
            later=Button("5 分钟后",()=>Change(()=>engine.Finish("later")));
            done=Button("✓ 完成",()=>Change(()=>engine.Finish("done")),true);
            var line=new Grid { Height=100 };
            line.Children.Add(Row(Stack(Row(cue,counter),hint),cardLane));
            var card=Box(Stack(Row(cardTitle,remaining,Button("×",()=>Change(()=>engine.Finish("skip")))),
                stepText,line,new Border { Background=mint,Child=progress,Margin=new Thickness(0,3,0,9) },
                Row(later,done)),Brushes.White,14);
            later.HorizontalAlignment=HorizontalAlignment.Left;
            card.BorderBrush=mint; card.BorderThickness=new Thickness(2);
            bubble.Content=card;
        }
        static readonly Brush[] colors={green,Ink("#6054B4"),orange};
        void UpdateCard(Guide g) {
            var m=engine.active;
            var accent=g.phase==null ? green : colors[g.step];
            cardTitle.Text=m.name;
            remaining.Text=Time(m.duration-Math.Max(0,g.t));
            counter.Text=g.counter; cue.Text=g.cue; cue.Foreground=counter.Foreground=stepText.Foreground=progress.Background=accent;
            stepText.Text=string.Join("    ",g.steps.Select((s,i)=>i==g.step?"● "+s:s));
            hint.Text=(m.id=="pelvic" && g.t<m.duration?"方块触线上提，消失放松\n":"")+g.tip;
            cardLane.Show(engine,g);
            progress.Width=332*Math.Min(1,Math.Max(0,g.t/m.duration));
            later.Visibility=engine.Snoozable ? Visibility.Visible:Visibility.Hidden;
            done.Visibility=g.t>=0?Visibility.Visible:Visibility.Hidden;
        }
        sealed class BeatLane : FrameworkElement {
            Engine engine; Guide guide;
            public BeatLane() { Width=88; Height=82; Margin=new Thickness(4); Visibility=Visibility.Collapsed; }
            public void Show(Engine model, Guide g) {
                bool visible=model.active?.id=="pelvic" && g.t<model.active.duration;
                Visibility=visible ? Visibility.Visible:Visibility.Collapsed;
                if(visible) { engine=model; guide=g; InvalidateVisual(); }
            }
            protected override void OnRender(DrawingContext d) {
                if(guide==null) return;
                d.DrawRoundedRectangle(paper,null,new Rect(0,0,88,82),10,10);
                d.PushClip(new RectangleGeometry(new Rect(0,0,88,72)));
                for(int i=0;i<engine.catalog.stages.Length;i++) {
                    var p=engine.catalog.stages[i];
                    for(int j=0;j<p.count;j++) {
                        double y=72-(p.first+j*p.period-guide.t)*32;
                        if(y<=0) break;
                        if(y-32*p.hold>=72) continue;
                        d.DrawRoundedRectangle(colors[i],null,new Rect(12,y-p.hold*32,64,p.hold*32),5,5);
                        d.DrawRectangle(Brushes.White,null,new Rect(19,y-5,50,2));
                    }
                }
                d.Pop();
                d.DrawRectangle(guide.lifting?colors[guide.step]:muted,null,new Rect(4,71,80,3));
            }
        }
    }
}
