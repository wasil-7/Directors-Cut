import stat
from tools.portable_entry import prepare_model_store


def test_repeat_launch_can_clean_read_only_model_directories(tmp_path):
    root = tmp_path / "models"
    child = root / "manifests-v2"
    child.mkdir(parents=True)
    child.chmod(stat.S_IREAD)
    prepare_model_store(root)
    assert child.stat().st_mode & stat.S_IWRITE
    child.rmdir()
