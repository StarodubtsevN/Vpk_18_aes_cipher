#!/usr/bin/env python3
# ============================================================================
# gen_memfile.py - генерация данных для RAM и эталонных результатов.
#
# Создаёт два файла (по одному слову 128 бит в строке, 32 hex-символа):
#   memfile.dat  - открытые тексты (для ram.sv: $readmemh("memfile.dat", ...))
#   expected.dat - ожидаемые шифртексты (считает эталонная модель aes_ref.py)
#
# Блок 0 - открытый текст из тестбенча (вектор FIPS-197 C.1), остальные
# блоки псевдослучайные (фиксированное зерно, результат повторяется).
#
# Запуск:  python gen_memfile.py [папка_для_файлов]
# ============================================================================
import random
import sys
from pathlib import Path

import aes_ref

N = 128                                              # число блоков (глубина RAM)
KEY = 0x000102030405060708090A0B0C0D0E0F             # ключ из тестбенча
FIRST = 0x00112233445566778899AABBCCDDEEFF           # открытый текст из тестбенча
FIRST_EXPECTED = 0x69C4E0D86A7B0430D8CDB78070B4C55A  # эталон FIPS-197 C.1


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
