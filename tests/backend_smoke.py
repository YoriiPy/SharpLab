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

def main():
    code = "using System; class Player{public int Health{get;set;} public void Heal(){}} class P{static void Main(){var p=new Player(); p.}}"
    ms, result = post("api/analyze", {"files":[{"path":"Program.cs","text":code}],"path":"Program.cs","position":code.rindex("p.")+2})
    names = [x["displayText"] for x in result["completions"]]
    assert "Health" in names and "Heal" in names, names
    print("analyze ok", ms, "ms", names[:6])
    ms, result = post("api/run", {"files":[{"path":"Program.cs","text":"using System; class P{static void Main(){Console.WriteLine(2+3);}}"}],"stdin":""})
    assert result["stdout"].strip() == "5", result
    print("run ok", ms, "ms")
    code = "class Player{public void Heal(){}} class P{static void Main(){var p=new Player(); p.Heal();}}"
    ms, result = post("api/rename", {"files":[{"path":"Program.cs","text":code}],"path":"Program.cs","position":code.rindex("Heal")+2,"newName":"Cure"})
    assert "Cure" in result[0]["text"] and "Heal" not in result[0]["text"], result
    print("rename ok", ms, "ms")

if __name__ == "__main__":
    main()
