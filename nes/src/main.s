; JUNKYARD SURVIVAL for the NES (prototype)
; NROM-256 (mapper 0), ca65 syntax, assembled by tools/asm6502.py
;
; main.s    iNES header, start-up, NMI, the PPU write buffer, input,
;           text pages, the main loop and its screens
; world.s   the screens of the dump: loading, drawing, cells, collision
; player.s  Junkman: walking, fuel, chicken, hearts, picking up, hitting
; actors.s  rats, gulls, the excavator, shrimps, aliens, the tramp; sprites
; hud.s     the status bar and its messages
; tarp.s    crafting on the tarp: shapes and recipes
; shop.s    the junk shop and its alien customers
; night.s   the mattress: a job for the night, the log in the morning
; story.s   title, intro, memories, passing out, pause, the ending
; sound.s   sound effects (pulse 2) and the music player

.segment "HEADER"
    .byte "NES", $1A
    .byte 2             ; 2 x 16 KB PRG
    .byte 1             ; 1 x 8 KB CHR
    .byte $00           ; mapper 0, horizontal mirroring (no scrolling)
    .byte $00
    .res 8, 0

.include "../build/config.inc"   ; numbers from config.py
.include "../build/world.inc"    ; constants first; its data goes in RODATA below

PPUCTRL   = $2000
PPUMASK   = $2001
PPUSTATUS = $2002
OAMADDR   = $2003
PPUSCROLL = $2005
PPUADDR   = $2006
PPUDATA   = $2007
OAMDMA    = $4014
JOY1      = $4016
JOY2      = $4017

PAD_A      = $80
PAD_B      = $40
PAD_SELECT = $20
PAD_START  = $10
PAD_UP     = $08
PAD_DOWN   = $04
PAD_LEFT   = $02
PAD_RIGHT  = $01

DIR_DOWN  = 0
DIR_UP    = 1
DIR_LEFT  = 2
DIR_RIGHT = 3

; terrain flags (terrain_flags in world.inc)
F_SOLID = 1
F_TOXIC = 2
F_MOULD = 4
F_SHOP  = 8
F_BED   = 16
F_DOOR  = 32
F_SOCK  = 64
F_ROUGH = 128

MAP_W    = 16
MAP_H    = 13
MAP_TOP  = 32           ; pixel y of map row 0 (under the status bar)
MAX_ACT  = 6
VB_SIZE  = 192
VB_LIMIT = 100          ; bytes written in one vblank, at most

; screens of the main loop
ST_TITLE = 0
ST_TEXT  = 1
ST_PLAY  = 2
ST_TARP  = 3
ST_SHOP  = 4
ST_BED   = 5
ST_PAUSE = 6
ST_END   = 7

Q_SHELTER  = 1
Q_WEAPON   = 2
Q_CAR      = 4
Q_FIRST3   = 7          ; all three: the better ones open
Q_BSHELTER = 8
Q_BWEAPON  = 16
Q_BCAR     = 32

.segment "ZEROPAGE"
nmi_count:  .res 1
ppu_busy:   .res 1      ; nonzero: rendering is off, main code owns the PPU
vb_go:      .res 1      ; the buffer is complete, the NMI may write it
vb_len:     .res 1
vb_tmp:     .res 1
pad:        .res 1
pad_new:    .res 1
ptr:        .res 2
ptr2:       .res 2
vaddr:      .res 2
tmp:        .res 8
rng:        .res 2
state:      .res 1
text_next:  .res 2      ; where a text page goes when A is pressed
oam_i:      .res 1
; the world
scr:        .res 1      ; the screen of the dump you are on
; the player whose turn it is. With 2 players, swap_players trades this
; block with p2_save (the other one): px to pb_end, keep it in one piece.
px:         .res 1
py:         .res 1
pacc:       .res 1      ; sub-pixel steps
pdir:       .res 1
panim:      .res 1
pmoving:    .res 1
hp:         .res 1
fuel:       .res 1
fuel_t:     .res 1
swing_t:    .res 1
swing_id:   .res 1      ; player 1 even, player 2 odd
hurt_t:     .res 1
toxic_t:    .res 1
sick:       .res 1      ; seconds
dizzy:      .res 1      ; seconds
greasy:     .res 1      ; seconds
ko:         .res 1      ; 2 players: seconds left out cold
sec_t:      .res 1
hb_x0:      .res 1      ; the swing's hit box (see swing_box)
hb_y0:      .res 1
hb_x1:      .res 1
hb_y1:      .res 1
carry_n:    .res 1      ; the junk this player carries, newest last
carry:      .res 8
wp_kind:    .res 1      ; the weapon in hand: 0 none, 1 weapon, 2 better
wp_shaft:   .res 1      ; the items it is made of (shown as their sprites)
wp_head:    .res 1
wp_extra:   .res 1      ; $FF none
wp_dmg:     .res 1
pb_end:
PB_SIZE = 36            ; = pb_end - px (count again when adding one)
; shared by both players
cur_p:      .res 1      ; whose block is in px...: 0 or 1
two_p:      .res 1      ; 1 = two players
pad1:       .res 1
pad1_new:   .res 1
pad2:       .res 1
pad2_new:   .res 1
tgt_x:      .res 1      ; the player an actor goes for
tgt_y:      .res 1
moved:      .res 1      ; walked into another screen this frame
chicken:    .res 1
coins:      .res 1      ; 0-255
memories:   .res 1
quests:     .res 1      ; Q_* bits: the quests done
shovel:     .res 1      ; 1 = the team has a shovel
driving:    .res 1      ; 1 = in the car (the driver is drv_p; the other rides)
drv_p:      .res 1
car_away:   .res 1      ; 1 = the car is not on its build spots at the camp
car_scr:    .res 1      ; where it is parked (car_away, not driving)
car_x:      .res 1
car_y:      .res 1
map_scr:    .res 1      ; the screen whose cells are in map
sh_saved:   .res 1      ; 1 = sh_map holds the inside of the shelter
photos:     .res 1      ; the photos found (bit = photo_scr index; last = the digger's)
tramp_i:    .res 1
msg_t:      .res 1
hud_dirty:  .res 1
status_old: .res 1
; menus
cur:        .res 1
cur_old:    .res 1
sel:        .res 1      ; tarp: which carried things are on the tarp
matches:    .res 1      ; tarp: one bit per recipe that fits
match_i:    .res 1
mood:       .res 1      ; shop: the customer's mood, 0-MOOD_MAX16
cust:       .res 1
job:        .res 1
num:        .res 1
; the night
hours:      .res 1
clock:      .res 1
work:       .res 1
hungry:     .res 1
row:        .res 1
; sound
snd_on:     .res 1
snd_ptr:    .res 2
snd_left:   .res 1
snd_env:    .res 1
snd_vol:    .res 1
snd_decay:  .res 1
snd_dcount: .res 1
snd_per:    .res 2
snd_slide:  .res 1
snd_hi:     .res 1
song:       .res 1
snd_tmp:    .res 1
mu_on:      .res 1
mu_bar:     .res 1
mu_step:    .res 1
mu_t:       .res 1
mu_ptr:     .res 2
mu_vol:     .res 1
mu_dc:      .res 1
hat_vol:    .res 1
mu_tr:      .res 1
mu_plo:     .res 1
mu_age:     .res 1

.segment "OAM"
oam: .res 256

.segment "BSS"
vbuf:      .res VB_SIZE
map:       .res MAP_W * MAP_H
attr:      .res 64
picked_lo: .res 32      ; junk picked up, one bit per junk letter of a screen
picked_hi: .res 32
msg_buf:   .res 30
msg_i:     .res 1
prices:    .res 8
; actors
a_type:  .res MAX_ACT
a_x:     .res MAX_ACT
a_y:     .res MAX_ACT
a_hp:    .res MAX_ACT
a_st:    .res MAX_ACT
a_t:     .res MAX_ACT
a_dx:    .res MAX_ACT
a_dy:    .res MAX_ACT
a_acc:   .res MAX_ACT
a_face:  .res MAX_ACT   ; $40 = facing left (sprite flipped)
a_flash: .res MAX_ACT
a_hit:   .res MAX_ACT   ; the swing that last hit it
a_anim:  .res MAX_ACT
a_hop:   .res MAX_ACT   ; aliens: height of the jump
bed_x:   .res 1
bed_y:   .res 1
sock_item: .res 32      ; what is in each build spot ($FF = nothing)
p2_save: .res PB_SIZE  ; the other player (see swap_players)
both_fn: .res 2       ; for_both calls this for each player

.segment "CODE"

.proc reset
    sei
    cld
    ldx #$40
    stx $4017           ; no APU frame IRQ
    ldx #$FF
    txs
    inx
    stx PPUCTRL
    stx PPUMASK
    stx $4010
    bit PPUSTATUS
:   bit PPUSTATUS       ; first vblank
    bpl :-
    txa
:   sta $00,x           ; clear RAM
    sta $0300,x
    sta $0400,x
    sta $0500,x
    sta $0600,x
    sta $0700,x
    inx
    bne :-
    lda #$FF
:   sta oam,x           ; hide all sprites
    inx
    bne :-
:   bit PPUSTATUS       ; second vblank
    bpl :-

    lda #$5A
    sta rng
    lda #$C3
    sta rng+1
    inc ppu_busy
    jsr load_palettes
    lda #%10001000      ; NMI on, sprites at $1000, background at $0000
    sta PPUCTRL
    jsr sound_init
    jsr show_title

main_loop:
    jsr read_pad
    jsr state_frame
    jsr wait_frame
    jmp main_loop
.endproc

.proc state_frame
    ldx state
    lda state_hi,x
    pha
    lda state_lo,x
    pha
    rts
.endproc

state_lo: .lobytes title_frame-1, text_frame-1, play_frame-1, tarp_frame-1, shop_frame-1
          .lobytes bed_frame-1, pause_frame-1, end_frame-1
state_hi: .hibytes title_frame-1, text_frame-1, play_frame-1, tarp_frame-1, shop_frame-1
          .hibytes bed_frame-1, pause_frame-1, end_frame-1

.proc nmi
    pha
    txa
    pha
    tya
    pha
    inc nmi_count
    lda ppu_busy
    bne sound
    lda #0
    sta OAMADDR
    lda #>oam
    sta OAMDMA
    lda vb_go
    beq scroll
    ldx #0              ; the write buffer: len, hi, lo, bytes ... 0
    bit PPUSTATUS
next:
    ldy vbuf,x
    beq flushed
    lda vbuf+1,x
    sta PPUADDR
    lda vbuf+2,x
    sta PPUADDR
    inx
    inx
    inx
:   lda vbuf,x
    sta PPUDATA
    inx
    dey
    bne :-
    jmp next
flushed:
    lda #0
    sta vb_len
    sta vbuf
    sta vb_go
scroll:
    lda #%10001000
    sta PPUCTRL
    bit PPUSTATUS
    lda #0
    sta PPUSCROLL
    sta PPUSCROLL
sound:
    jsr sfx_update
    jsr music_update
    pla
    tay
    pla
    tax
    pla
    rti
.endproc

.proc irq
    rti
.endproc

; let the NMI write the buffer, and wait for it
.proc wait_frame
    lda #1
    sta vb_go
    lda nmi_count
:   cmp nmi_count
    beq :-
    rts
.endproc

; ---------------------------------------------------------------- the write buffer
; vb_open: A = number of bytes, vaddr = PPU address. Returns X = where the
; bytes go (sta vbuf,x / inx). Then vb_close with that X.
.proc vb_open
    sta vb_tmp
    clc
    adc vb_len
    adc #4
    bcs full
    cmp #VB_LIMIT       ; what fits in one vblank, next to the sprite DMA
    bcc :+
full:
    lda ppu_busy        ; no room: let this frame's buffer go out first
    bne :+              ; (rendering off: nothing would empty it)
    jsr wait_frame
:   ldx vb_len
    lda vb_tmp
    sta vbuf,x
    lda vaddr+1
    sta vbuf+1,x
    lda vaddr
    sta vbuf+2,x
    inx
    inx
    inx
    rts
.endproc

.proc vb_close
    stx vb_len
    lda #0
    sta vbuf,x
    rts
.endproc

; vaddr = the name table address of tile row A, column Y ($2000 + 32*row + col)
.proc set_vaddr
    sta vaddr+1
    lda #0
    lsr vaddr+1
    ror a
    lsr vaddr+1
    ror a
    lsr vaddr+1
    ror a
    sta vaddr
    tya
    clc
    adc vaddr
    sta vaddr
    lda vaddr+1
    adc #$20
    sta vaddr+1
    rts
.endproc

; queue the string at ptr (0-terminated, at most 32) at row A, column Y
.proc vb_text
    jsr set_vaddr
    ldy #0
:   lda (ptr),y
    beq :+
    iny
    bne :-
:   tya
    beq done
    jsr vb_open
    ldy #0
:   lda (ptr),y
    beq :+
    sta vbuf,x
    inx
    iny
    bne :-
:   jmp vb_close
done:
    rts
.endproc

; queue one character A at row tmp+5, column Y
.proc vb_char
    pha
    lda tmp+5
    jsr set_vaddr
    lda #1
    jsr vb_open
    pla
    sta vbuf,x
    inx
    jmp vb_close
.endproc

; ---------------------------------------------------------------- rendering on and off

; turn rendering off at the next vblank; the main code then owns the PPU
.proc ppu_off
    jsr wait_frame
    lda #1
    sta ppu_busy
    lda #0
    sta PPUMASK
    sta vb_len
    sta vbuf
    rts
.endproc

; turn rendering on at the next vblank
.proc ppu_on
    lda nmi_count
:   cmp nmi_count
    beq :-
    lda #%10001000
    sta PPUCTRL
    bit PPUSTATUS
    lda #0
    sta PPUSCROLL
    sta PPUSCROLL
    lda #%00011110      ; background and sprites, left 8 pixels too
    sta PPUMASK
    lda #0
    sta ppu_busy
    rts
.endproc

.proc load_palettes
    bit PPUSTATUS
    lda #$3F
    sta PPUADDR
    lda #$00
    sta PPUADDR
    ldx #0
:   lda palettes,x
    sta PPUDATA
    inx
    cpx #32
    bne :-
    rts
.endproc

; clear name table 0 to spaces and its attributes to palette A (0-3);
; rendering must be off. Hides the sprites too.
.proc clear_screen
    tax
    lda attr_fill,x
    pha
    bit PPUSTATUS
    lda #$20
    sta PPUADDR
    lda #$00
    sta PPUADDR
    lda #' '
    ldy #30
:   ldx #32
:   sta PPUDATA
    dex
    bne :-
    dey
    bne :--
    pla
    ldx #64
:   sta PPUDATA
    dex
    bne :-
    jmp hide_sprites
.endproc
attr_fill: .byte $00, $55, $AA, $FF

.proc hide_sprites
    lda #$FF
    ldx #0
:   sta oam,x
    inx
    bne :-
    rts
.endproc

; print the string at ptr at row A, column Y, straight to the PPU
; (rendering off). Returns Y = the length.
.proc print_at
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    ldy #0
:   lda (ptr),y
    beq done
    sta PPUDATA
    iny
    bne :-
done:
    rts
.endproc

; print a text page (see page() in build.py) at ptr, from column 2
.proc print_page
    ldy #0
    lda (ptr),y
    sta row
    inc ptr
    bne line
    inc ptr+1
line:
    ldy #0
    lda (ptr),y
    cmp #$FF
    beq done
    lda row
    ldy #2
    jsr print_at
    iny                 ; past the 0
    tya
    clc
    adc ptr
    sta ptr
    bcc :+
    inc ptr+1
:   inc row
    jmp line
done:
    rts
.endproc

; ---------------------------------------------------------------- input and dice

.proc read_pad
    lda pad1
    pha
    lda pad2
    pha
    lda #1
    sta JOY1
    sta pad2            ; a 1 that falls out after 8 reads
    lsr a
    sta JOY1
:   lda JOY1
    and #$03
    cmp #1
    rol pad1
    lda JOY2
    and #$03
    cmp #1
    rol pad2
    bcc :-
    pla
    eor #$FF
    and pad2
    sta pad2_new
    pla
    eor #$FF
    and pad1
    sta pad1_new
    ora pad2_new        ; menus and 1 player: either pad
    sta pad_new
    lda pad1
    ora pad2
    sta pad
    rts
.endproc

; trade the playing block (px ... pb_end) with p2_save. A, X, Y lost
.proc swap_players
    ldx #PB_SIZE - 1
:   lda px,x
    ldy p2_save,x
    sta p2_save,x
    sty px,x
    dex
    bpl :-
    lda cur_p
    eor #1
    sta cur_p
    rts
.endproc

; call the routine at both_fn for the player in px..., then (2 players)
; for the other one
.proc for_both
    jsr call
    lda two_p
    beq done
    jsr swap_players
    jsr call
    jsr swap_players
done:
    rts
call:
    jmp (both_fn)
.endproc

; A = a random byte (16-bit Galois LFSR); X, Y kept
.proc random
    lda rng+1
    lsr a
    ror rng
    bcc :+
    eor #$B4
:   sta rng+1
    eor rng
    rts
.endproc

; ---------------------------------------------------------------- a generic text page
; ptr = the page, text_next = where A goes (the address of a routine),
; A = the song to play ($FF = keep).
.proc show_text
    pha
    lda ptr
    pha
    lda ptr+1
    pha
    jsr ppu_off
    lda #1
    jsr clear_screen
    pla
    sta ptr+1
    pla
    sta ptr
    jsr print_page
    jsr ppu_on
    pla
    cmp #$FF
    beq :+
    jsr music_play
:   lda #ST_TEXT
    sta state
    lda #30             ; don't let a held A skip the page at once
    sta msg_t
    rts
.endproc

.proc text_frame
    lda msg_t
    beq :+
    dec msg_t
    rts
:   lda pad_new
    and #PAD_A | PAD_START
    beq done
    lda #SFX_MENU
    jsr sfx
    jmp (text_next)
done:
    rts
.endproc

; 2-digit number A (0-99) into msg_buf (or the next free place); see hud.s
; ---------------------------------------------------------------- modules

.include "world.s"
.include "build.s"
.include "car.s"
.include "player.s"
.include "actors.s"
.include "hud.s"
.include "tarp.s"
.include "shop.s"
.include "night.s"
.include "story.s"
.include "sound.s"

.segment "RODATA"
.include "../build/gfx.inc"
.include "../build/items.inc"
.include "../build/text.inc"
.include "../build/world_data.inc"
.include "../build/config_data.inc"

.segment "VECTORS"
    .addr nmi, reset, irq

.segment "CHARS"
    .incbin "../build/game.chr"
