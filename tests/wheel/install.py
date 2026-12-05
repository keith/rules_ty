import shutil
import sys
from pathlib import Path

if __name__ == "__main__":
    destination = Path(sys.argv[2]) / "site-packages" / "wheel_fixture"
    destination.mkdir(parents=True)
    shutil.copyfile(sys.argv[1], destination / "__init__.pyi")
