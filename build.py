import subprocess
import os
import shutil
import zipfile
from datetime import datetime

def build_windows():
    print("🚀 Starting Flutter Windows build...")
    try:
        # On Windows, we need shell=True to find 'flutter' (which is actually flutter.bat)
        subprocess.run(["flutter", "build", "windows"], check=True, shell=True)
        print("✅ Build successful!")
    except subprocess.CalledProcessError as e:
        print(f"❌ Build failed with error: {e}")
        return False
    except FileNotFoundError:
        print("❌ Error: 'flutter' command not found. Please ensure Flutter is in your PATH.")
        return False
    return True

def package_build(project_name="geoaim"):
    # Path to the release folder
    build_dir = os.path.join("build", "windows", "x64", "runner", "Release")
    
    if not os.path.exists(build_dir):
        print(f"❌ Build directory not found: {build_dir}")
        return

    timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
    zip_name = f"{project_name}_windows_{timestamp}.zip"
    
    print(f"📦 Packaging build into {zip_name}...")
    
    try:
        # Create a zip of the build contents
        shutil.make_archive(zip_name.replace(".zip", ""), 'zip', build_dir)
        print(f"✅ Packaging complete! File: {zip_name}")
    except Exception as e:
        print(f"❌ Packaging failed: {e}")

if __name__ == "__main__":
    if build_windows():
        package_build()
