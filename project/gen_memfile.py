#!/usr/bin/env python3
import random
import sys
from pathlib import Path

import aes_ref
N = 128                                                         # количество блоков в памяти
KEY            = 0x2b7e151628aed2a6abf7158809cf4f3c             # ключ с платы
FIRST          = 0x3243f6a8885a308d313198a2e0370734             # data_in
FIRST_EXPECTED = 0x3925841d02dc09fbdc118597196a0b32             # FIPS-197 Appendix B


def main():
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent

    rng = random.Random(2026)
    plain = [FIRST] + [rng.getrandbits(128) for _ in range(N - 1)]
    cipher = [aes_ref.encrypt(KEY, p, verbose=False) for p in plain]

    assert cipher[0] == FIRST_EXPECTED, "модель не совпала с вектором FIPS-197"

    (out_dir / "memfile.dat").write_text("".join(f"{p:032x}\n" for p in plain))
    (out_dir / "expected.dat").write_text("".join(f"{c:032x}\n" for c in cipher))

    print(f"записано {N} блоков в {out_dir}")
    print(f"блок 0: plaintext  = {plain[0]:032x}")
    print(f"        ciphertext = {cipher[0]:032x}")


if __name__ == "__main__":
    main()
