using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

namespace DeskBuddy {
    partial class Desktop : Application {
        static readonly string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"DeskBuddy");
        static readonly string path = Path.Combine(folder,"settings.json");
        static readonly JavaScriptSerializer json = new JavaScriptSerializer();
        readonly DispatcherTimer timer = new DispatcherTimer(DispatcherPriority.Background);
        Window pet, bubble;
        readonly Image dragon = new Image(), mascot = new Image();
        Forms.NotifyIcon tray;
        Engine engine;
        Settings cfg;
        BitmapSource[] frames;
        string current;
        Move displayed;
        bool drag, savingFailed;
        Point press;

        [STAThread]
        static void Main() {
            bool first;
            using(var mutex = new Mutex(true, @"Local\wen2go.DeskBuddy",out first)) {
                if(!first) { MessageBox.Show("工位搭子已在运行，请从托盘打开。"); return; }
                var app=new Desktop { ShutdownMode=ShutdownMode.OnExplicitShutdown };
                app.Startup += (s,e)=>app.Open();
                app.Run();
            }
        }
        static Stream Asset(string file) => typeof(Desktop).Assembly.GetManifestResourceStream(file);
        void Open() {
            Catalog catalog;
            using(var input=new StreamReader(Asset("catalog.json"))) catalog=json.Deserialize<Catalog>(input.ReadToEnd());
            try { if(File.Exists(path)) cfg=json.Deserialize<Settings>(File.ReadAllText(path)); }
            catch(Exception) {
                MessageBox.Show("提醒设置读取失败。请先备份并检查 "+path+"。原文件已保留。","工位搭子");
                Shutdown(); return;
            }
            if(cfg==null) cfg=new Settings();
            engine=new Engine(catalog,cfg,DateTime.Now);
            engine.Changed+=Save;
            var bounds=SystemParameters.WorkArea;
            if(cfg.x==-1 && cfg.y==-1) { cfg.x=bounds.Right-115; cfg.y=bounds.Bottom-28; }
            pet=Overlay("奶龙");
            bubble=Overlay("跟练提醒");
            pet.Content=dragon;
            pet.MouseLeftButtonDown+=(s,e)=> { press=e.GetPosition(pet); drag=false; };
            pet.MouseMove+=(s,e)=> {
                if(e.LeftButton!=MouseButtonState.Pressed || drag || (e.GetPosition(pet)-press).Length<4) return;
                drag=true;
                try { pet.DragMove(); } catch(InvalidOperationException) { return; }
                cfg.x=pet.Left+pet.Width/2; cfg.y=pet.Top+pet.Height;
                Place(); Save();
            };
            pet.MouseLeftButtonUp+=(s,e)=> { if(!drag) ShowPanel(); };
            var menu = new ContextMenu();
            void Item(string text,Action handle) {
                var option=new MenuItem {Header=text}; option.Click+=(s,e)=>handle(); menu.Items.Add(option);
            }
            Item("打开工位搭子",ShowPanel);
            Item("暂停或恢复提醒",()=>Change(engine.Pause));
            Item("退出工位搭子",()=>Shutdown());
            pet.ContextMenu=menu;
            tray=new Forms.NotifyIcon { Icon=System.Drawing.Icon.ExtractAssociatedIcon(Assembly.GetExecutingAssembly().Location),
                Text="工位搭子 · 点击打开", Visible=true, ContextMenuStrip=new Forms.ContextMenuStrip() };
            tray.MouseClick+=(s,e)=> { if(e.Button==Forms.MouseButtons.Left) ShowPanel(); };
            tray.ContextMenuStrip.Items.Add("打开工位搭子",null,(s,e)=>ShowPanel());
            tray.ContextMenuStrip.Items.Add("暂停或恢复提醒",null,(s,e)=>Change(engine.Pause));
            tray.ContextMenuStrip.Items.Add("找回奶龙",null,(s,e)=>Change(()=>{
                cfg.hidden=false; cfg.x=SystemParameters.WorkArea.Right-115; cfg.y=SystemParameters.WorkArea.Bottom-28; }));
            tray.ContextMenuStrip.Items.Add("退出工位搭子",null,(s,e)=>Shutdown());
            InitPanel();
            InitCard();
            Microsoft.Win32.SystemEvents.PowerModeChanged+=(s,e)=> {
                if(e.Mode==Microsoft.Win32.PowerModes.Resume) Dispatcher.BeginInvoke(new Action(()=>{engine.Advance(DateTime.Now,true);Refresh();}));
            };
            Exit+=(s,e)=> { timer.Stop(); tray.Visible=false; tray.Dispose(); Save(); };
            timer.Tick+=(s,e)=>Refresh();
            ShowPanel(); timer.Start();
        }
        void Save() {
            try {
                Directory.CreateDirectory(folder);
                File.WriteAllText(path+".new",json.Serialize(cfg));
                if(File.Exists(path)) File.Replace(path+".new",path,null); else File.Move(path+".new",path);
            } catch(Exception) {
                if(!savingFailed) { savingFailed=true; MessageBox.Show("无法保存设置，请检查 "+folder,"工位搭子"); }
            }
        }
        static Window Overlay(string name) => new Window {
            Title=name, WindowStyle=WindowStyle.None, ResizeMode=ResizeMode.NoResize, AllowsTransparency=true,
            Topmost=true, ShowActivated=false, ShowInTaskbar=false, Background=Brushes.Transparent
        };
        void Place() {
            var desktop=new Rect(SystemParameters.VirtualScreenLeft,SystemParameters.VirtualScreenTop,
                SystemParameters.VirtualScreenWidth,SystemParameters.VirtualScreenHeight);
            double scale=desktop.Width/Math.Max(1,Forms.SystemInformation.VirtualScreen.Width);
            var screen=Forms.Screen.FromPoint(new System.Drawing.Point((int)(cfg.x/scale),(int)(cfg.y/scale))).WorkingArea;
            var area=new Rect(screen.Left*scale,screen.Top*scale,screen.Width*scale,screen.Height*scale);
            double x=Math.Max(area.Left, Math.Min(area.Right-pet.Width,cfg.x-pet.Width/2));
            double y=Math.Max(area.Top, Math.Min(area.Bottom-pet.Height,cfg.y-pet.Height));
            pet.Left=x; pet.Top=y;
            bubble.Left=Math.Max(area.Left,Math.Min(area.Right-bubble.Width,x+(pet.Width-bubble.Width)/2));
            bubble.Top=y>=area.Top+bubble.Height ? y-bubble.Height : Math.Min(area.Bottom-bubble.Height,y+pet.Height);
        }
        void SetFrame(string clip,int frame) {
            if(clip!=current) {
                BitmapImage sheet=new BitmapImage();
                using(var file=Asset(clip+".png")) {
                    sheet.BeginInit(); sheet.StreamSource=file; sheet.CacheOption=BitmapCacheOption.OnLoad; sheet.EndInit(); sheet.Freeze();
                }
                int w=sheet.PixelWidth/6;
                frames=Enumerable.Range(0,24).Select(i=>{
                    var frameImage=new CroppedBitmap(sheet,new Int32Rect(i%6*w,i/6*w,w,w));
                    frameImage.Freeze(); return (BitmapSource)frameImage;
                }).ToArray();
                current=clip;
            }
            dragon.Source=mascot.Source=frames[Math.Max(0,Math.Min(frame,23))];
        }
        void Change(Action action) {
            engine.Advance(DateTime.Now);
            action(); Save(); Rebuild(); Refresh();
        }
        void Refresh() {
            var now=DateTime.Now;
            int day=cfg.day;
            bool wasQuiet=engine.Quiet;
            engine.Advance(now);
            var active=engine.active;
            bool cheering=engine.celebrated>now;
            bool show=active!=null || cheering || !(cfg.hidden || engine.Quiet);
            int size=active!=null||cheering ? 148 : (int)(1.48*Math.Min(100,Math.Max(25,cfg.percent)));
            if(pet.Width!=size) { pet.Width=pet.Height=size; Place(); }
            if(active!=displayed || day!=cfg.day || wasQuiet!=engine.Quiet) { displayed=active; Rebuild(); }
            var guide=active==null ? null : new Guide(engine.catalog,active,engine.Seconds);
            if (show || panel.IsVisible) {
                if(guide!=null) SetFrame(guide.clip,guide.frame);
                else if(cheering) SetFrame("done",23-(int)((engine.celebrated-now).TotalSeconds*8));
                else SetFrame("idle",SystemParameters.ClientAreaAnimation ? (int)(now.TimeOfDay.TotalSeconds%4.8*5) : 0);
            }
            if(show && !pet.IsVisible) { Place();pet.Show(); }
            if(!show && pet.IsVisible) pet.Hide();
            if(guide!=null) {
                UpdateCard(guide);
                if(!bubble.IsVisible) { Place();bubble.Show(); }
            } else if(bubble.IsVisible) bubble.Hide();
            if(panel.IsVisible) UpdateHeader(guide);
            double ms=active?.id=="pelvic"? 40 : guide!=null||cheering ? 80 :
                (show||panel.IsVisible) && SystemParameters.ClientAreaAnimation ? 200 : panel.IsVisible ? 1000 : 10000;
            if (guide==null && engine.Next!=null) {
                var until=engine.Deadline(engine.Next).AddSeconds(engine.Next=="drink"?0:-3)-now;
                ms=Math.Min(ms,Math.Max(20,until.TotalMilliseconds));
            }
            timer.Interval=TimeSpan.FromMilliseconds(ms);
        }
    }
}
