from flask import Flask, request, jsonify, send_from_directory
from flask_cors import CORS
import shutil, os
import re
import threading
import time
import sys
import yt_dlp

app = Flask(__name__, static_folder='static', static_url_path='')
CORS(app)

# Global thread-safe download queue state
download_queue = {}
queue_lock = threading.Lock()

# Auto-resolve Windows/macOS/Linux Desktop path
def get_download_path():
    """Return the path to the user's Downloads folder. Creates it if missing."""
    downloads = os.path.join(os.path.expanduser('~'), 'Downloads')
    try:
        os.makedirs(downloads, exist_ok=True)
    except Exception as e:
        print(f"[ERROR] Could not create Downloads folder: {e}")
    return downloads
    """Return the path to the user's Desktop folder.
    On Windows, uses the user's home directory. Falls back to the current working directory.
    """
    # Primary method: expanduser resolves to the user's home directory
    desktop = os.path.join(os.path.expanduser('~'), 'Desktop')
    if os.path.isdir(desktop):
        return desktop
    # Secondary method: environment variables
    home = os.environ.get('USERPROFILE') or os.environ.get('HOME')
    if home:
        desktop = os.path.join(home, 'Desktop')
        if os.path.isdir(desktop):
            return desktop
        # Attempt to create the Desktop folder if missing
        try:
            os.makedirs(desktop, exist_ok=True)
            return desktop
        except Exception:
            pass
    # Fallback to current working directory
    return os.getcwd()

def sanitize_filename(name):
    # Replace invalid Windows filename characters: < > : " / \ | ? *
    sanitized = re.sub(r'[<>:"/\\|?*]', '_', name).strip()
    return sanitized[:80] if len(sanitized) > 80 else (sanitized or "video")

def format_duration(seconds):
    if not seconds:
        return "0:00"
    seconds = int(seconds)
    hours = seconds // 3600
    minutes = (seconds % 3600) // 60
    secs = seconds % 60
    if hours > 0:
        return f"{hours}:{minutes:02d}:{secs:02d}"
    return f"{minutes}:{secs:02d}"

@app.route('/')
def serve_index():
    return app.send_static_file('index.html')

@app.route('/api/video-info', methods=['POST'])
def get_video_info():
    data = request.json or {}
    url = data.get('url', '').strip()
    
    if not url:
        return jsonify({"status": "error", "message": "Please enter a valid YouTube URL."}), 400
        
    ydl_opts = {
        'skip_download': True,
        'quiet': True,
        'no_warnings': True,
    }
    
    try:
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            info = ydl.extract_info(url, download=False)
            
            video_data = {
                "id": info.get('id', ''),
                "title": info.get('title', 'Unknown Title'),
                "thumbnail": info.get('thumbnail') or (info.get('thumbnails')[-1]['url'] if info.get('thumbnails') else ''),
                "duration": format_duration(info.get('duration')),
                "author": info.get('uploader') or info.get('channel', 'Unknown Channel'),
            }
            
            # Map clean formats
            formats = [
                {"id": "best", "label": "Best Quality (Default Muxed)"},
                {"id": "720p", "label": "High Definition 720p (MP4)"},
                {"id": "480p", "label": "Standard Quality 480p (MP4)"},
                {"id": "360p", "label": "Mobile Quality 360p (MP4)"},
                {"id": "audio", "label": "High Quality Audio (MP3)"}
            ]
            
            return jsonify({
                "status": "success",
                "video": video_data,
                "formats": formats
            })
            
    except Exception as e:
        error_msg = str(e).split('\n')[0]
        # Clean up common error messages
        error_msg = error_msg.replace("ERROR:", "").strip()
        return jsonify({"status": "error", "message": f"Failed to retrieve video: {error_msg}"}), 500

def run_download_thread(task_id, url, format_id, title, download_dir=None):
    # Resolve download directory: use provided path or fall back to default
    if download_dir:
        download_path = download_dir
    else:
        download_path = get_download_path()
    # Debug: log resolved paths
    print(f"[DEBUG] Download folder resolved to: {download_path}")
    print(f"[DEBUG] Current working directory: {os.getcwd()}")
    # Test write permission on download folder
    try:
        test_path = os.path.join(download_path, "__download_test__.txt")
        with open(test_path, "w") as f:
            f.write("desktop write test")
        print("[DEBUG] Download folder write test succeeded.")
        os.remove(test_path)
    except Exception as write_err:
        print(f"[ERROR] Desktop write test failed: {write_err}")
    safe_title = sanitize_filename(title)
    # Compute an ASCII‑only filename to avoid Explorer display issues
    ascii_name = re.sub(r'[^A-Za-z0-9_-]', '_', safe_title)
    
    
    # Progress hook closure to update state in-place
    def progress_hook(d):
        if d['status'] == 'downloading':
            total = d.get('total_bytes') or d.get('total_bytes_estimate') or 0
            downloaded = d.get('downloaded_bytes') or 0
            progress = (downloaded / total) if total > 0 else 0.0
            
            speed = d.get('speed') or 0.0
            if speed > 1024 * 1024:
                speed_str = f"{speed / (1024 * 1024):.1f} MB/s"
            elif speed > 1024:
                speed_str = f"{speed / 1024:.0f} KB/s"
            else:
                speed_str = f"{speed:.0f} B/s"
                
            eta = d.get('eta') or 0
            if eta:
                eta_str = f"{eta // 60:02d}:{eta % 60:02d}"
            else:
                eta_str = "--:--"
                
            with queue_lock:
                if task_id in download_queue:
                    download_queue[task_id].update({
                        "status": "downloading",
                        "progress": round(progress, 3),
                        "speed": speed_str,
                        "remainingTime": eta_str
                    })
        elif d['status'] == 'finished':
            with queue_lock:
                if task_id in download_queue:
                    download_queue[task_id].update({
                        "status": "completed",
                        "progress": 1.0,
                        "speed": "Finished",
                        "remainingTime": "00:00"
                    })

    # yt-dlp configurations
    ydl_opts = {
        'progress_hooks': [progress_hook],
        'quiet': True,
        'no_warnings': True,
    }
    
    # Map formats
    if format_id == 'audio':
        ydl_opts.update({
            'format': 'bestaudio/best',
            'outtmpl': os.path.join(download_path, f"{ascii_name}.%(ext)s"),
            'postprocessors': [{
                'key': 'FFmpegExtractAudio',
                'preferredcodec': 'mp3',
                'preferredquality': '192',
            }],
        })
    elif format_id == '720p':
        ydl_opts['format'] = 'best[height<=720]'
        ydl_opts['outtmpl'] = os.path.join(download_path, f"{ascii_name} (720p).%(ext)s")
    elif format_id == '480p':
        ydl_opts['format'] = 'best[height<=480]'
        ydl_opts['outtmpl'] = os.path.join(download_path, f"{ascii_name} (480p).%(ext)s")
    elif format_id == '360p':
        ydl_opts['format'] = 'best[height<=360]'
        ydl_opts['outtmpl'] = os.path.join(download_path, f"{ascii_name} (360p).%(ext)s")
    else:
        # Default best quality video (mp4 preferred)
        ydl_opts['format'] = 'best'
        ydl_opts['outtmpl'] = os.path.join(download_path, f"{ascii_name}.%(ext)s")
    # Debug: show where the file will be saved
    print(f"[DEBUG] yt-dlp outtmpl set to: {ydl_opts.get('outtmpl')}")

    try:
        # Execute the download
        with yt_dlp.YoutubeDL(ydl_opts) as ydl:
            # Debug: show where the file will be saved
            print(f"[DEBUG] yt-dlp outtmpl set to: {ydl_opts.get('outtmpl')}")
            ydl.download([url])
            print(f"[DEBUG] Download completed for task: {task_id}")
        # Debug: list files in target locations
        try:
            print("[DEBUG] Files in download folder:")
            for f in os.listdir(download_path):
                print(f"  {f}")
        except Exception as e:
            print("[DEBUG] Error listing download folder: {e}")
        try:
            cwd = os.getcwd()
            print("[DEBUG] Files in current working directory:")
            for f in os.listdir(cwd):
                print(f"  {f}")
        except Exception as e:
            print(f"[DEBUG] Error listing CWD: {e}")
            

    except Exception as e:
        error_msg = str(e).split('\n')[0].replace("ERROR:", "").strip()
        # Fallback: if audio download failed due to missing FFmpeg, retry as regular bestaudio stream
        if format_id == 'audio' and "ffmpeg" in error_msg.lower():
            try:
                # Re-attempt download as standard format without extraction
                ydl_opts.pop('postprocessors', None)
                ydl_opts['outtmpl'] = os.path.join(download_path, f"{ascii_name}.%(ext)s")
                with yt_dlp.YoutubeDL(ydl_opts) as ydl:
                    ydl.download([url])
                with queue_lock:
                    if task_id in download_queue:
                        download_queue[task_id].update({
                            "status": "completed",
                            "progress": 1.0,
                            "speed": "Completed (AAC)",
                            "remainingTime": "00:00"
                        })
                return
            except Exception as inner_e:
                error_msg = str(inner_e).split('\n')[0].replace("ERROR:", "").strip()
                
        with queue_lock:
            if task_id in download_queue:
                download_queue[task_id].update({
                    "status": "failed",
                    "error": error_msg,
                    "speed": "Error",
                    "remainingTime": "--:--"
                })

@app.route('/api/download', methods=['POST'])
def start_download():
    data = request.json or {}
    url = data.get('url', '').strip()
    format_id = data.get('format_id', 'best')
    title = data.get('title', 'YouTube Video')
    thumbnail = data.get('thumbnail', '')
    author = data.get('author', 'Unknown Channel')
    video_id = data.get('video_id', 'video')
    # Optional custom download directory supplied by client
    custom_path = data.get('download_path')
    if custom_path:
        # Expand user shortcuts and ensure directory exists
        custom_path = os.path.expanduser(custom_path)
        try:
            os.makedirs(custom_path, exist_ok=True)
        except Exception as e:
            return jsonify({"status": "error", "message": f"Invalid download_path: {e}"}), 400

    if not url:
        return jsonify({"status": "error", "message": "Missing URL"}), 400

    task_id = f"{video_id}_{format_id}_{int(time.time())}"
    
    # Initialize queue task
    with queue_lock:
        download_queue[task_id] = {
            "id": task_id,
            "title": title,
            "thumbnail": thumbnail,
            "author": author,
            "quality": format_id.upper() if format_id != 'best' else "BEST",
            "status": "waiting",
            "progress": 0.0,
            "speed": "0 KB/s",
            "remainingTime": "--:--",
            "error": None
        }
        
    # Start thread
    thread = threading.Thread(target=run_download_thread, args=(task_id, url, format_id, title, custom_path))
    thread.daemon = True
    thread.start()
    
    return jsonify({"status": "success", "task_id": task_id})

@app.route('/api/queue', methods=['GET'])
def get_queue():
    with queue_lock:
        # Return queue items sorted: newest downloads first
        sorted_queue = list(download_queue.values())
        sorted_queue.reverse()
        return jsonify({
            "status": "success",
            "queue": sorted_queue
        })

@app.route('/api/queue/clear', methods=['POST'])
def clear_queue():
    with queue_lock:
        to_delete = [
            tid for tid, task in download_queue.items() 
            if task['status'] in ('completed', 'failed')
        ]
        for tid in to_delete:
            del download_queue[tid]
            
        return jsonify({"status": "success", "queue": list(download_queue.values())})

@app.route('/api/queue/remove/<task_id>', methods=['POST'])
def remove_task(task_id):
    with queue_lock:
        if task_id in download_queue:
            # We don't terminate active downloads easily in python threads, 
            # but we can remove it from view
            del download_queue[task_id]
            return jsonify({"status": "success"})
        return jsonify({"status": "error", "message": "Task not found"}), 404

if __name__ == '__main__':
    # Start the server locally on port 5000
    app.run(host='127.0.0.1', port=5000, debug=False)
