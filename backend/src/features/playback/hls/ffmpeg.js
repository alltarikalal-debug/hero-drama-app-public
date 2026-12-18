'use strict';
/**
 * One ffmpeg invocation, with real progress and a hard timeout.
 *
 * Progress comes from ffmpeg's own `-progress pipe:1` stream (out_time_us),
 * not from guessing: the dashboard and the admin API show the number ffmpeg
 * reported. stderr is kept (tail only) so a failure carries ffmpeg's reason
 * instead of "exit code 1".
 */
const { spawn } = require('node:child_process');
const { FFMPEG_BIN } = require('./probe');

function runFfmpeg(args, { durationSeconds = 0, onProgress = null, timeoutMs = 0, label = 'ffmpeg' } = {}) {
  return new Promise((resolve, reject) => {
    const full = ['-hide_banner', '-nostdin', '-y', ...args, '-progress', 'pipe:1', '-nostats'];
    const child = spawn(FFMPEG_BIN, full, { stdio: ['ignore', 'pipe', 'pipe'] });
    let stderr = '';
    let outBuf = '';
    let lastEmit = 0;
    let killedFor = null;
    const timer = timeoutMs
      ? setTimeout(() => { killedFor = `timeout after ${Math.round(timeoutMs / 1000)}s`; child.kill('SIGKILL'); }, timeoutMs)
      : null;

    child.stdout.on('data', (d) => {
      outBuf += d.toString();
      const lines = outBuf.split('\n');
      outBuf = lines.pop();
      for (const line of lines) {
        const m = /^out_time_us=(\d+)/.exec(line.trim());
        if (m && durationSeconds > 0 && onProgress) {
          const now = Date.now();
          if (now - lastEmit > 400) {
            lastEmit = now;
            const seconds = Number(m[1]) / 1e6;
            onProgress(Math.max(0, Math.min(1, seconds / durationSeconds)), seconds);
          }
        }
      }
    });
    child.stderr.on('data', (d) => { stderr = (stderr + d.toString()).slice(-8000); });
    child.on('error', (e) => { if (timer) clearTimeout(timer); reject(new Error(`${label}: could not start ffmpeg (${e.message})`)); });
    child.on('close', (code) => {
      if (timer) clearTimeout(timer);
      if (code === 0) return resolve({ stderrTail: stderr });
      const tail = stderr.split('\n').filter(Boolean).slice(-6).join(' | ');
      reject(new Error(`${label}: ffmpeg exited ${code}${killedFor ? ` (${killedFor})` : ''}${tail ? ' — ' + tail : ''}`));
    });
  });
}

module.exports = { runFfmpeg };
