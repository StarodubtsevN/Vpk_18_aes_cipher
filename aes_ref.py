#!/usr/bin/env python3
# ============================================================================
# aes_ref.py - эталонная модель шифрования AES-128 на Python.
#
# Назначение: проверить результат RTL (ModelSim) независимой программой.
# Ключи и открытые тексты здесь те же, что в тестбенче tb/tb_aes_core.sv.
#
# Скрипт печатает:
#   - раундовые ключи Key[0]..Key[10] (в RTL они лежат в round_key_mem);
#   - состояние после каждого раунда (в ModelSim это сигнал dut/state_r
#     в момент записи в конце состояния S_ADD);
#   - итоговый шифртекст (в ModelSim это ciphertext).
# ============================================================================

# --- Векторы из тестбенча (ключ, открытый текст, ожидаемый шифртекст) ------
VECTORS = [
    ("FIPS-197 C.1",
     0x000102030405060708090a0b0c0d0e0f,
     0x00112233445566778899aabbccddeeff,
     0x69c4e0d86a7b0430d8cdb78070b4c55a),
    ("FIPS-197 B",
     0x2b7e151628aed2a6abf7158809cf4f3c,
     0x3243f6a8885a308d313198a2e0370734,
     0x3925841d02dc09fbdc118597196a0b32),
]

# --- S-box: считаем по определению, без таблицы ----------------------------
def gmul(a, b):
    """Умножение в GF(2^8) с полиномом x^8 + x^4 + x^3 + x + 1."""
    p = 0
    for _ in range(8):
        if b & 1:
            p ^= a
        hi = a & 0x80
        a = (a << 1) & 0xFF
        if hi:
            a ^= 0x1B
        b >>= 1
    return p

def inverse(a):
    """Обратный элемент в GF(2^8) (для 0 результат 0)."""
    if a == 0:
        return 0
    for x in range(1, 256):
        if gmul(a, x) == 1:
            return x

def rotl8(x, n):
    return ((x << n) | (x >> (8 - n))) & 0xFF

def make_sbox():
    sbox = []
    for a in range(256):
        b = inverse(a)
        sbox.append(b ^ rotl8(b, 1) ^ rotl8(b, 2) ^ rotl8(b, 3) ^ rotl8(b, 4) ^ 0x63)
    return sbox

SBOX = make_sbox()

# --- Работа с 128-битным числом как с 16 байтами (байт 0 - старший) --------
def to_bytes(x):
    return [(x >> (120 - 8 * i)) & 0xFF for i in range(16)]

def from_bytes(b):
    x = 0
    for v in b:
        x = (x << 8) | v
    return x

# --- Преобразования раунда -------------------------------------------------
def sub_bytes(state):
    return [SBOX[b] for b in state]

def shift_rows(state):
    # индекс байта = 4 * столбец + строка
    out = [0] * 16
    for col in range(4):
        for row in range(4):
            out[4 * col + row] = state[4 * ((col + row) % 4) + row]
    return out

def xtime(b):
    return ((b << 1) & 0xFF) ^ (0x1B if b & 0x80 else 0)

def mix_columns(state):
    out = [0] * 16
    for c in range(4):
        s0, s1, s2, s3 = state[4 * c: 4 * c + 4]
        out[4 * c + 0] = xtime(s0) ^ (xtime(s1) ^ s1) ^ s2 ^ s3
        out[4 * c + 1] = s0 ^ xtime(s1) ^ (xtime(s2) ^ s2) ^ s3
        out[4 * c + 2] = s0 ^ s1 ^ xtime(s2) ^ (xtime(s3) ^ s3)
        out[4 * c + 3] = (xtime(s0) ^ s0) ^ s1 ^ s2 ^ xtime(s3)
    return out

def add_round_key(state, round_key):
    return [s ^ k for s, k in zip(state, round_key)]

# --- Расширение ключа ------------------------------------------------------
def key_expansion(key):
    """Возвращает список из 11 раундовых ключей (каждый - 16 байт)."""
    kb = to_bytes(key)
    w = [kb[4 * i: 4 * i + 4] for i in range(4)]
    rcon = 1
    for i in range(4, 44):
        t = list(w[i - 1])
        if i % 4 == 0:
            t = t[1:] + t[:1]                 # RotWord
            t = [SBOX[b] for b in t]          # SubWord
            t[0] ^= rcon                      # Rcon
            rcon = xtime(rcon)
        w.append([a ^ b for a, b in zip(w[i - 4], t)])
    return [sum(w[4 * r: 4 * r + 4], []) for r in range(11)]

# --- Шифрование одного блока -----------------------------------------------
def encrypt(key, plaintext, verbose=True):
    round_keys = key_expansion(key)
    if verbose:
        for r, rk in enumerate(round_keys):
            print(f"  Key[{r:2d}]        = {from_bytes(rk):032x}")

    state = add_round_key(to_bytes(plaintext), round_keys[0])
    if verbose:
        print(f"  после раунда 0  = {from_bytes(state):032x}   (plaintext ^ Key[0])")

    for r in range(1, 11):
        state = sub_bytes(state)
        state = shift_rows(state)
        if r != 10:                           # в последнем раунде MixColumns нет
            state = mix_columns(state)
        state = add_round_key(state, round_keys[r])
        if verbose:
            print(f"  после раунда {r:2d}  = {from_bytes(state):032x}")

    return from_bytes(state)

# --- Основная часть --------------------------------------------------------
if __name__ == "__main__":
    all_ok = True
    for name, key, plaintext, expected in VECTORS:
        print(f"=== {name} ===")
        print(f"  key            = {key:032x}")
        print(f"  plaintext      = {plaintext:032x}")
        result = encrypt(key, plaintext)
        print(f"  ciphertext     = {result:032x}")
        print(f"  ожидалось      = {expected:032x}")
        ok = (result == expected)
        print("  РЕЗУЛЬТАТ: " + ("СОВПАДАЕТ" if ok else "НЕ СОВПАДАЕТ"))
        print()
        all_ok = all_ok and ok

    print("ИТОГ: " + ("все векторы совпали" if all_ok else "есть расхождения"))
