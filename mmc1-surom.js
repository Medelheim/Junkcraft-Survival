// MMC1 / SUROM mapper for jsnes (mapper 1 with 512 KB PRG and CHR-RAM).
//
// jsnes 2.1.0's own mapper 1 gets three things wrong that Cartology relies on:
//   * in 32 KB mode it uses the whole PRG value as a 32 KB bank number
//     (hardware ignores bit 0: PRG value 2 = 32 KB bank 1),
//   * the 256 KB outer bank (CHR0 bit 4 on SUROM) only takes effect on the
//     next PRG write, and the fixed bank at $C000 never follows it,
//   * writing $80 (the Reset stub's STA $8000) does not remap $C000 to the
//     last bank, so the jump back to the menu lands in the game's code.
// This version recomputes the whole PRG map after every register change,
// the way the board does. Battery RAM at $6000-$7FFF is left to jsnes's
// base mapper (always enabled), which calls onBatteryRamWrite.
//
// Usage: installSurom(nes) once after the first nes.loadROM(); every later
// loadROM()/reset() of a mapper 1 ROM then gets this mapper.
export function installSurom(nes) {
  const Mapper0 = findBase(nes.mmap);
  const romProto = Object.getPrototypeOf(nes.rom);
  if (romProto.__suromInstalled) return;
  const original = romProto.createMapper;

  class SUROM extends Mapper0 {
    constructor(n) {
      super(n);
      this.shift = 0;
      this.shiftCount = 0;
      this.control = 0x0c; // power-on: 16 KB mode, last bank fixed at $C000
      this.chr0 = 0;
      this.chr1 = 0;
      this.prg = 0;
      this.loaded = [-1, -1];
    }

    write(address, value) {
      if (address < 0x8000) {
        super.write(address, value);
        return;
      }
      if (value & 0x80) {
        this.shift = 0;
        this.shiftCount = 0;
        this.control |= 0x0c;
        this.apply();
        return;
      }
      this.shift |= (value & 1) << this.shiftCount;
      if (++this.shiftCount < 5) return;
      const v = this.shift;
      this.shift = 0;
      this.shiftCount = 0;
      switch ((address >> 13) & 3) {
        case 0: this.control = v; break;
        case 1: this.chr0 = v; break;
        case 2: this.chr1 = v; break;
        default: this.prg = v; break;
      }
      this.apply();
    }

    apply() {
      // Mirroring: 0 one-screen low, 1 one-screen high, 2 vertical, 3 horizontal.
      const rom = this.nes.rom;
      const m = this.control & 3;
      const mir = m === 0 ? rom.SINGLESCREEN_MIRRORING
        : m === 1 ? rom.SINGLESCREEN_MIRRORING2
        : m === 2 ? rom.VERTICAL_MIRRORING
        : rom.HORIZONTAL_MIRRORING;
      if (mir !== this.mir) {
        this.mir = mir;
        this.nes.ppu.setMirroring(mir);
      }

      // PRG: 16 KB bank numbers, outer 256 KB half from CHR0 bit 4.
      const count = rom.romCount;
      const outer = count > 16 ? (this.chr0 & 0x10) : 0;
      const inner = this.prg & 0x0f;
      let lo, hi;
      switch ((this.control >> 2) & 3) {
        case 0:
        case 1: lo = outer | (inner & 0x0e); hi = lo | 1; break; // 32 KB
        case 2: lo = outer; hi = outer | inner; break;           // $8000 fixed to first
        default: lo = outer | inner; hi = outer | 0x0f; break;   // $C000 fixed to last
      }
      this.setBank(0, lo % count);
      this.setBank(1, hi % count);

      // CHR-ROM carts (not Cartology, which has CHR-RAM): normal MMC1 banking.
      if (rom.vromCount > 0) {
        if (this.control & 0x10) {
          this.loadVromBank(this.chr0 % rom.vromCount, 0x0000);
          this.loadVromBank(this.chr1 % rom.vromCount, 0x1000);
        } else {
          this.load8kVromBank(this.chr0 & 0x1e, 0x0000);
        }
      }
    }

    // NES Four Score (4-player adapter), switched on with nes.fourScore = true
    // (online play with 3 or 4 players). Each port then sends 24 bits: its
    // first pad (1 or 2), its second pad (3 or 4), then a signature the games
    // check: bit 20 set on $4016, bit 19 set on $4017. Off: a plain console.
    joy1Read() { return this.nes.fourScore ? this.fourScoreRead(0) : super.joy1Read(); }
    joy2Read() { return this.nes.fourScore ? this.fourScoreRead(1) : super.joy2Read(); }
    fourScoreRead(port) {
      this._syncJoypadOutput();
      const c = this.nes.controllers;
      const first = c[port ? 2 : 1], second = c[port ? 4 : 3];
      if (this.joypadOutputBit0) return first.state[0];
      const k = port ? this.joy2StrobeState : this.joy1StrobeState;
      let v;
      if (k < 8) v = first.state[k];
      else if (k < 16) v = second ? second.state[k - 8] : 0;
      else if (k < 24) v = k === (port ? 18 : 19) ? 1 : 0;
      else v = 1;
      if (k < 24) { if (port) this.joy2StrobeState++; else this.joy1StrobeState++; }
      return v;
    }

    setBank(slot, bank) {
      if (this.loaded[slot] === bank) return;
      this.loaded[slot] = bank;
      this.loadRomBank(bank, slot ? 0xc000 : 0x8000);
    }

    loadROM() {
      if (!this.nes.rom.valid) throw new Error("MMC1: invalid ROM");
      this.loaded = [-1, -1];
      this.mir = -1;
      this.apply();
      this.loadCHRROM();
      this.loadBatteryRam();
      this.nes.cpu.requestIrq(this.nes.cpu.IRQ_RESET);
    }

    // The console's Reset button: the CPU restarts, the PPU and APU are
    // quietened, but cart RAM, NES RAM and the MMC1 registers stay as they are.
    softReset() {
      this.regWrite(0x2000, 0);
      this.regWrite(0x2001, 0);
      this.regWrite(0x4015, 0);
      this.nes.cpu.requestIrq(this.nes.cpu.IRQ_RESET);
    }
  }

  romProto.createMapper = function () {
    return this.mapperType === 1 ? new SUROM(this.nes) : original.call(this);
  };
  romProto.__suromInstalled = true;
}

function findBase(mapper) {
  // Walk up from jsnes's own mapper to its NROM base class (Mapper0).
  let proto = Object.getPrototypeOf(mapper);
  while (Object.getPrototypeOf(proto) !== Object.prototype) proto = Object.getPrototypeOf(proto);
  return proto.constructor;
}
