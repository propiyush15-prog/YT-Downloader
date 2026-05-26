import subprocess
import sys
import time
import webbrowser
import os

def check_and_install_dependencies():
    print("=" * 60)
    print(" YouTube Video Downloader - Auto Setup & Bootstrapper ")
    print("=" * 60)
    
    required = {'flask', 'flask-cors', 'yt-dlp'}
    installed = set()
    
    # Try importing each dependency to see if it is installed
    try:
        import flask
        installed.add('flask')
    except ImportError:
        pass
        
    try:
        import flask_cors
        installed.add('flask-cors')
    except ImportError:
        pass
        
    try:
        import yt_dlp
        installed.add('yt-dlp')
    except ImportError:
        pass

    missing = required - installed
    if missing:
        print(f"[Setup] Missing packages found: {', '.join(missing)}")
        print("[Setup] Running pip to install missing dependencies. Please wait...")
        try:
            subprocess.check_call([sys.executable, "-m", "pip", "install", *missing])
            print("[Setup] Dependencies installed successfully!")
        except Exception as e:
            print(f"[Error] Failed to install dependencies: {e}")
            print("[Error] Please try running 'pip install flask flask-cors yt-dlp' manually.")
            sys.exit(1)
    else:
        print("[Setup] All required packages are already installed.")

def start_server_and_browser():
    print("[Server] Starting local Flask backend server...")
    
    # Start app.py as a background subprocess
    # Cwd matches current folder, use sys.executable to ensure we use the same Python interpreter
    server_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "app.py")
    
    server_process = None
    try:
        server_process = subprocess.Popen([sys.executable, server_path], stdout=sys.stdout, stderr=sys.stderr)
        
        # Give Flask 1.5 seconds to start up before popping the browser
        time.sleep(1.5)
        
        url = "http://127.0.0.1:5000"
        print(f"[Browser] Automatically opening application in your default browser: {url}")
        webbrowser.open(url)
        
        print("\n" + "=" * 60)
        print(" APPLICATION RUNNING SUCCESSFULLY!")
        print(" Press Ctrl+C in this terminal window to shut down the server.")
        print("=" * 60 + "\n")
        
        # Keep waiting for the server to finish or user to interrupt
        while True:
            time.sleep(1)
            
    except KeyboardInterrupt:
        print("\n[Server] Shutting down backend server...")
        if server_process:
            server_process.terminate()
            server_process.wait()
        print("[Server] Shutdown complete. Goodbye!")
    except Exception as e:
        print(f"[Error] An unexpected error occurred: {e}")
        if server_process:
            server_process.terminate()

if __name__ == "__main__":
    check_and_install_dependencies()
    start_server_and_browser()
