using System;
using System.Collections.Generic;
using System.Linq;

namespace DeskBuddy {
    public class Move {
        public string id, name, tip, template;
        public string[] steps;
        public bool seated;
        public int duration;
        public double period, intro;
    }
    public class Phase {
        public string id, name, cue, hint, color;
        public int count;
        public double first, period, hold;
        public double End => first + count * period;
    }
    public class Catalog {
        public List<Move> items;
        public Phase[] stages;
    }
    public class Settings {
        public List<Move> custom = new List<Move>();
        public List<string> plan; // null rotates all exercises, empty disables exercise reminders
        public Dictionary<string,int> minutes = new Dictionary<string,int>{{"drink",50},{"stand",60}};
        public List<string> off = new List<string>();
        public bool workOnly, hidden;
        public int percent = 100, index;
        public double x = -1, y = -1;
        public DateTime pauseUntil;
        public int day;
        public Dictionary<string,int> counts = new Dictionary<string,int>();
    }

    public class Guide {
        public string clip, cue, counter, tip;
        public string[] steps;
        public int step = -1, frame;
        public double t;
        public bool lifting;
        public Phase phase;

        public Guide(Catalog catalog, Move m, double seconds) {
            t = seconds;
            tip = m.tip;
            clip = m.template ?? m.id;
            steps = m.id == "pelvic" ? catalog.stages.Select(p => p.name+" "+p.count+" 次").ToArray() : m.steps;
            if (t < 0) {
                clip = "yawn";
                cue = "准备开始";
                counter = Math.Ceiling(-t)+" 秒";
                frame = Math.Max(0, (int)((t+3)*8));
                return;
            }
            if (m.id == "pelvic") {
                if (t >= m.duration) {
                    clip = "idle"; cue = "跟练结束"; counter = "50 / 50 次";
                    tip = "点「完成」记录本次跟练。"; return;
                }
                step = Array.FindIndex(catalog.stages, p => t < p.End);
                phase = catalog.stages[step];
                clip = phase.id;
                tip = phase.hint;
                int prior = catalog.stages.Take(step).Sum(p => p.count);
                double elapsed = t - phase.first;
                int n = elapsed < 0 ? -1 : (int)((elapsed+1e-7)/phase.period);
                double position = elapsed - n*phase.period;
                lifting = n >= 0 && position+1e-7 < phase.hold;
                cue = n < 0 ? "准备"+phase.name : lifting ? phase.cue : "充分放松";
                counter = (prior+n+1)+" / 50 次";
                frame = n < 0 ? 0 : Math.Max(0, (int)(position*24/phase.period));
                return;
            }
            if (steps.Length == 3) {
                double edge = Math.Min(2, m.duration/3.0);
                step = t < edge ? 0 : t < m.duration-edge ? 1 : 2;
                counter = "第 "+(step+1)+" / 3 步";
                frame = m.intro == 0 ? (int)(t*24/m.period + 1e-7)%24 :
                    t < m.intro ? (int)(t*6/m.intro) : 6+(int)((t-m.intro)*18/m.period + 1e-7)%18;
            } else {
                int cycles = Math.Max(1,(int)Math.Floor(m.duration/m.period+0.5));
                double progress = t*cycles/m.duration;
                int rounds = clip=="march" ? 3 : 1;
                int beat = (int)(progress*rounds*2);
                step = beat%2;
                counter = "第 "+(beat/2+1)+" / "+(rounds*cycles)+" 轮";
                frame = (int)((progress%1)*24);
            }
            cue = steps[step];
        }
    }

    public class Engine {
        public readonly Settings cfg;
        public readonly Catalog catalog;
        public readonly Dictionary<string,DateTime> due = new Dictionary<string,DateTime>();
        readonly Dictionary<string,Move> retry = new Dictionary<string,Move>();
        public Move active;
        public DateTime start, celebrated, now;
        DateTime available;
        string running;
        public event Action Changed = delegate {};
        public Engine(Catalog c, Settings s, DateTime clock) {
            cfg=s; catalog=c; now=clock;
            cfg.plan?.RemoveAll(id => !Exercises.Any(m=>m.id==id));
            Reset();
            Advance(now);
        }
        public IEnumerable<Move> Exercises => cfg.custom.Concat(catalog.items.Where(m=>m.id!="drink" && m.id!="stand"));
        public IEnumerable<string> Slots => (cfg.plan ?? new List<string>{"all"}).Concat(new[]{"drink","stand"});
        public int Minutes(string id) => cfg.minutes.TryGetValue(id,out var n) ? Math.Min(180,Math.Max(1,n)) : 45;
        public int Count(string id) => id=="all" ? cfg.counts.Where(k=>k.Key!="drink"&&k.Key!="stand").Sum(k=>k.Value) :
            cfg.counts.TryGetValue(id,out var n)? n:0;
        public bool Enabled(string id) => !cfg.off.Contains(id);
        public bool Paused => cfg.pauseUntil > now;
        public bool Quiet => Paused || (cfg.workOnly && (now.DayOfWeek==DayOfWeek.Sunday || now.DayOfWeek==DayOfWeek.Saturday || now.Hour<9 || now.Hour>=18));
        public bool Snoozable => active!=null && !Quiet && running!=null && Enabled(running) && Seconds < active.duration;
        public double Seconds => (now-start).TotalSeconds;
        public string Next => Quiet ? null : Slots.Where(due.ContainsKey).OrderBy(id=>due[id]).FirstOrDefault();
        public DateTime Deadline(string slot) => due[slot] < available ? available : due[slot];
        public Move Planned(string id) {
            if (retry.TryGetValue(id,out var move)) return move;
            if (id=="all") return Exercises.ElementAt(cfg.index % Exercises.Count());
            return catalog.items.Concat(cfg.custom).First(m=>m.id==id);
        }
        string Slot(Move m) {
            if (m.id=="stand" || m.id=="drink") return m.id;
            return cfg.plan==null ? "all" : cfg.plan.Contains(m.id)? m.id : null;
        }
        void Reset() {
            active=null; running=null; available=celebrated=DateTime.MinValue; retry.Clear(); due.Clear();
            foreach (var key in Slots) Schedule(key);
        }
        void Schedule(string key) {
            retry.Remove(key);
            if (Enabled(key)) due[key]=now.AddMinutes(Minutes(key)); else due.Remove(key);
        }
        public void ChangeSchedule(string key, int minutes, bool on) {
            cfg.minutes[key]=Math.Max(1,Math.Min(180,minutes));
            cfg.off.Remove(key); if(!on) cfg.off.Add(key);
            if(!on && running==key) { active=null; running=null; }
            if (running!=key) Schedule(key);
            Changed();
        }
        public void Choose(Move m, bool add) {
            if(cfg.plan==null) {
                due.Remove("all"); retry.Remove("all"); cfg.plan=new List<string>();
                if(running=="all") running=null;
            }
            if(add && !cfg.plan.Contains(m.id)) {
                cfg.plan.Insert(0,m.id);
                if(!cfg.minutes.ContainsKey(m.id)) cfg.minutes[m.id]=Minutes("all");
                if(active==m) running=m.id; else Schedule(m.id);
            } else if(!add) {
                cfg.plan.Remove(m.id); due.Remove(m.id); retry.Remove(m.id);
                cfg.minutes.Remove(m.id); cfg.off.Remove(m.id);
                if (running==m.id) { active=null; running=null; }
            }
            Changed();
        }
        public void Restore() {
            if(cfg.plan?.Count!=0) return;
            cfg.plan=null; Schedule("all"); Changed();
        }
        public void Add(Move m) {
            cfg.custom.Insert(0,m);
            cfg.index++;
            Changed();
        }
        public void Remove(Move m) {
            if (m.template==null) return;
            if (active==m) Finish("skip");
            if (retry.ContainsValue(m)) Schedule(Slot(m));
            if (cfg.plan!=null) Choose(m,false);
            if(cfg.custom.IndexOf(m)<cfg.index) cfg.index--;
            cfg.custom.Remove(m); cfg.index%=Exercises.Count();
            cfg.counts.Remove(m.id); cfg.minutes.Remove(m.id); cfg.off.Remove(m.id);
            Changed();
        }
        public void Pause() {
            cfg.pauseUntil = Paused ? DateTime.MinValue : now.AddHours(1);
            Reset(); Changed();
        }
        public void SetWork(bool value) {
            bool old=Quiet; cfg.workOnly=value; if(Quiet!=old) Reset();
            Changed();
        }
        public void Advance(DateTime clock, bool wake=false) {
            bool old=Quiet;
            var elapsed=(clock-now).TotalSeconds;
            now=clock;
            int day = now.Year*1000 + now.DayOfYear;
            if(day!=cfg.day) { cfg.day=day; cfg.counts.Clear(); Changed(); }
            bool missed=elapsed>90 && (active!=null || (Next!=null && now>Deadline(Next).AddSeconds(90)));
            if (wake || old!=Quiet || missed || elapsed < -1) Reset();
            if(active!=null) {
                if(Seconds>=active.duration+(active.id=="pelvic"?4:0)) Finish("skip");
                return;
            }
            var key=Next;
            if(key==null) return;
            var deadline=Deadline(key);
            if (now >= deadline.AddSeconds(key=="drink"?0:-3)) Start(Planned(key),deadline);
        }
        public void Start(Move m,DateTime? at=null) {
            if(active!=null) Finish("skip");
            active=m; running=Slot(m); celebrated=DateTime.MinValue;
            start=at ?? now.AddSeconds(m.id=="drink" || m.id=="stand" ? 0:3);
            if(running==null) return;
            if(running=="all" && !retry.ContainsKey(running)) {
                cfg.index=(Exercises.ToList().IndexOf(m)+1)%Exercises.Count();
                Changed();
            }
            retry.Remove(running); due.Remove(running);
        }
        public void Finish(string result) {
            if (active==null) return;
            var m=active; var key=running;
            active=null; running=null;
            available=now.AddSeconds(Slots.Any(k=>Enabled(k) && Minutes(k)==1)?15:90);
            if(result=="done") { cfg.counts[m.id]=Count(m.id)+1; celebrated=now.AddSeconds(3); Changed(); }
            if(key==null || !Slots.Contains(key)) return;
            Schedule(key);
            if(result=="later" && Enabled(key)) { retry[key]=m; due[key]=now.AddMinutes(5); }
        }
    }
}
