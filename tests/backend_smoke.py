#!/usr/bin/env python3
"""Live SharpLab backend smoke tests. Token is read from the server token file by the operator wrapper, never printed."""
import json, os, sys, time, urllib.request

BASE = os.environ.get("SHARPLAB_BACKEND", "http://127.0.0.1:5187")
TOKEN = os.environ.get("SHARPLAB_TOKEN", "")

def post(path, data):
    req = urllib.request.Request(BASE + "/" + path, data=json.dumps(data).encode(),
        headers={"Content-Type": "application/json", "Authorization": "Bearer " + TOKEN})
    started = time.time()
    result = json.load(urllib.request.urlopen(req, timeout=20))
    return round((time.time() - started) * 1000), result

def get(path):
    req = urllib.request.Request(BASE + "/" + path)
    return json.load(urllib.request.urlopen(req, timeout=20))

def main():
    health = get("health")
    if os.environ.get("SHARPLAB_SMOKE_BASIC") != "1":
        assert health.get("sandbox") is True, health
    print("sandbox health ok", health.get("version"))
    code = "using System; class Player{public int Health{get;set;} public void Heal(){}} class P{static void Main(){var p=new Player(); p.}}"
    ms, result = post("api/analyze", {"files":[{"path":"Program.cs","text":code}],"path":"Program.cs","position":code.rindex("p.")+2})
    names = [x["displayText"] for x in result["completions"]]
    assert "Health" in names and "Heal" in names, names
    print("analyze ok", ms, "ms", names[:6])
    ms, result = post("api/run", {"files":[{"path":"Program.cs","text":"using System; class P{static void Main(){Console.WriteLine(2+3);}}"}],"stdin":""})
    assert result["stdout"].strip() == "5", result
    print("run ok", ms, "ms")
    ms, result = post("api/run", {"files":[{"path":"Program.cs","text":"using System; class P{static void Main(){Console.WriteLine(2+3);}}"}],"stdin":""})
    assert result["stdout"].strip() == "5", result
    print("run cache ok", ms, "ms")
    code = "class Player{public void Heal(){}} class P{static void Main(){var p=new Player(); p.Heal();}}"
    ms, result = post("api/rename", {"files":[{"path":"Program.cs","text":code}],"path":"Program.cs","position":code.rindex("Heal")+2,"newName":"Cure"})
    assert "Cure" in result[0]["text"] and "Heal" not in result[0]["text"], result
    print("rename ok", ms, "ms")
    ms, result = post("api/diagnostics", {"files":[{"path":"Program.cs","text":"using System; class P{static void Main(){int x = ;}}"}]})
    assert result and result[0]["code"] == "CS1525" and result[0]["length"] >= 1, result
    print("diagnostics span ok", ms, "ms", result[0]["code"], result[0]["start"], result[0]["length"])
    if os.environ.get("SHARPLAB_SMOKE_BASIC") == "1":
        print("basic smoke ok")
        return
        net = "using System; using System.Net.Http; class P{static void Main(){try{var c=new HttpClient();Console.WriteLine(c.GetStringAsync(\"http://example.com\").Result.Length);}catch{Console.WriteLine(\"blocked\");}}}"
        ms, result = post("api/run", {"files":[{"path":"Program.cs","text":net}],"stdin":""})
        assert "blocked" in result["stdout"], result
        print("network sandbox ok", ms, "ms")
        proc = "using System; using System.IO; class P{static void Main(){try{Console.WriteLine(File.ReadAllText(\"/proc/1/environ\").Contains(\"IDE_TOKEN\") ? \"leak\" : \"blocked\");}catch{Console.WriteLine(\"blocked\");}}}"
        ms, result = post("api/run", {"files":[{"path":"Program.cs","text":proc}],"stdin":""})
        assert "blocked" in result["stdout"], result
        print("proc sandbox ok", ms, "ms")
        loop = "using System; class P{static void Main(){long s=0; for(int i=0;i<1000000;i++) s+=i; Console.WriteLine(s);}}"
        ms, result = post("api/run", {"files":[{"path":"Program.cs","text":loop}],"stdin":""})
        assert result["stdout"].strip() == "499999500000", result
        assert ms < 3000, ms
        print("jit canary ok", ms, "ms")

if __name__ == "__main__":
    main()
