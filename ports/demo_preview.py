"""Record the preview's Nova 5 screens using the unmodified T22 tool."""
from bundle import HERE, TOOL, replace, verified_bytes
from matrix import EXPORTS, OUT, run


def main():
    target = HERE.parent / "tests" / "out"
    target.mkdir(parents=True, exist_ok=True)
    (OUT / "t22").mkdir(parents=True, exist_ok=True)
    release = verified_bytes(TOOL)
    probe = replace(release.decode("ascii"), "return {init=init,run=run}", EXPORTS).encode("ascii")
    names = {"demo-home", "demo-more", "demo-battery", "demo-exit"}
    for theme in range(1, 15):
        expected = run("t22", probe, "demo_preview", theme)
        actual = run("t22", release, "demo_preview", theme)
        assert set(expected) == names and len(set(expected.values())) == len(names)
        assert actual == expected, f"Demo LCD mismatch in theme {theme}"
        for name, frame in actual.items():
            (target / f"acro-t{theme}-{name}.raw").write_bytes(frame)
    print("PASS T22 demo, 14 themes, 56 matching release LCD frames")


if __name__ == "__main__":
    main()
