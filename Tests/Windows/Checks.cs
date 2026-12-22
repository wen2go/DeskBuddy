using System;
using System.IO;
using System.Linq;
using System.Text.Json;
using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;
using DeskBuddy;

class Checks {
    static void Check(bool test,string what) {
        if(!test) throw new Exception(what);
    }
    static void Main() {
        const string root="HarmonyOS/entry/src/main/resources/rawfile/";
        var data=JsonSerializer.Deserialize<Catalog>(File.ReadAllText(root+"catalog.json"),new JsonSerializerOptions{IncludeFields=true});
        var time=new DateTime(2026,12,21,10,0,0);
        var e=new Engine(data,new Settings(),time);
        Check(e.Exercises.Count()==20 && e.Minutes("stand")==60 && e.Minutes("drink")==50,"defaults");
        var run=data.items.First(m=>m.id=="pelvic");
        e.Advance(time.AddSeconds(2697));
        Check(e.active.id=="reach" && e.Seconds==-3,"yawn");
        e.Finish("later");
        e.Advance(time.AddSeconds(2997));
        Check(e.active.id=="reach","snooze");
        e.Finish("done");
        Check(e.Count("all")==1,"counts");
        e.Choose(run,true);
        e.ChangeSchedule(run.id,1,true);
        Check(!e.due.ContainsKey("all") && e.due.ContainsKey(run.id),"plan");
        e.Start(run); e.Advance(e.start); e.Advance(e.start.AddSeconds(89));
        Check(e.active==run,"active");
        e.Advance(e.start.AddSeconds(90)); Check(!e.Snoozable && e.active==run,"recap");
        e.Advance(e.start.AddSeconds(94)); Check(e.active==null,"dismiss");
        e.Choose(run,false); Check(e.Slots.Count()==2,"empty plan");
        e.Restore(); Check(e.Slots.Contains("all"),"rotation");
        var next=e.Planned("all");
        var custom=new Move{id="test",template="reach",duration=30};
        e.Add(custom);
        Check(e.Planned("all")==next,"keep rotation after insert");
        e.Choose(custom,true);
        e.Start(custom); e.Finish("later"); e.Remove(custom);
        Check(e.active==null && !e.due.ContainsKey(custom.id) && e.cfg.custom.Count==0,"remove snoozed custom");
        e.Restore(); Check(e.Planned("all")==next,"keep rotation after delete");
        e.ChangeSchedule("drink",1,true);
        e.ChangeSchedule("stand",1,true);
        e.Advance(e.Deadline("drink"));
        Check(e.active.id=="drink","drink");
        e.Finish("done");
        e.Advance(e.now.AddSeconds(11)); Check(e.active==null,"space out");
        e.Advance(e.now.AddSeconds(1)); Check(e.active.id=="stand" && e.Seconds==-3,"stand");
        e.Finish("done");
        e.Advance(e.now,true); Check(e.Next!=null && e.active==null,"wake");
        e.SetWork(true); e.Advance(time.AddHours(9)); Check(e.Quiet && e.Next==null,"hours");
        e.Pause(); Check(e.Paused,"pause");
        int lifts=0;
        bool prev=false;
        foreach(var m in data.items) {
            for(int i=-300;i<m.duration*100;i++) {
                var g=new Guide(data,m,i/100.0);
                Check(g.frame>=0 && g.frame<24 && g.step<g.steps.Length,m.id+" frame");
                if(m==run) {
                    if(g.lifting && !prev) lifts++;
                    prev=g.lifting;
                    if(i>=0) Check(g.counter==lifts+" / 50 次","pulse "+i);
                }
            }
        }
        Check(lifts==50,"50 lifts");
        using(var pe=new PEReader(File.OpenRead("Windows/bin/Release/net48/DeskBuddy.exe"))) {
            Check(pe.PEHeaders.CoffHeader.Machine==Machine.Amd64,"x64");
            var md=pe.GetMetadataReader();
            var files=md.ManifestResources.Select(h=>md.GetString(md.GetManifestResource(h).Name)).ToArray();
            var expected=Directory.GetFiles(root).Select(Path.GetFileName);
            Check(files.Order().SequenceEqual(expected.Order()),"embedded assets must match the current catalog directory");
            Console.WriteLine($"Windows engine PASS, {files.Length} embedded assets, {lifts} lifts, all 22 moves.");
        }
    }
}
