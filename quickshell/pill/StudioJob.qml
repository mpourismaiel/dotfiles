// StudioJob.qml — one asynchronous image job. No paths or ink go through a shell.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Process {
    id: worker
    property var request
    signal finished(var response)
    function run(job) {
        if (running) return;
        request = job;
        running = true;
    }
    command: ["python3", Quickshell.shellPath("studiobridge.py"), Quickshell.stateDir]
    stdinEnabled: true
    onStarted: write(JSON.stringify(request) + "\n")
    stdout: StdioCollector {
        onStreamFinished: {
            let reply;
            try { reply = JSON.parse(this.text); }
            catch (_) { reply = {ok:false, error:"Image helper failed. Check python-pyqt6."}; }
            worker.finished(reply);
        }
    }
}
