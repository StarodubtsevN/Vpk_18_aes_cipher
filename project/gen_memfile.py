#!/usr/bin/env python3
import random
import sys
from pathlib import Path

import aes_ref

N = 128                                              # number of blocks (RAM depth)
KEY = 0x000102030405060708090A0B0C0D0E0F             # key from the testbench
FIRST = 0x00112233445566778899AABBCCDDEEFF           # plaintext from the testbench
FIRST_EXPECTED = 0x69C4E0D86A7B0430D8CDB78070B4C55A  # reference FIPS-197 C.1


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
