from deep_research_v2 import __version__


def test_package_has_version() -> None:
    """包入口应暴露版本号，证明 v2 项目骨架可导入。"""
    assert __version__ == "0.1.0"
