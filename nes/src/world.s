; The screens of the dump: loading, drawing, cells and collision.
;
; map holds the 16 x 13 cells of the screen you are on: a terrain type
; (T_* in world.inc) or T_ITEM + an item number for junk on the ground.
; The screens in ROM never change; picked_lo/hi remember which of a
; screen's junk letters you took (all of it comes back each night).

.segment "CODE"

; A = a cell value -> A = its metatile; X, Y kept
.proc cell_mt
    cmp #$80
    bcs spot
    cmp #T_ITEM
    bcs item
    stx tmp+6
    tax
    lda terrain_mt,x
    ldx tmp+6
    rts
item:
    stx tmp+6
    sec
    sbc #T_ITEM
    tax
    lda item_mt,x
    ldx tmp+6
    rts
spot:
    stx tmp+6           ; a build spot: the piece in it, or the empty spot
    and #$7F
    tax
    lda sock_build,x    ; (the car's spots while the car is out: ground)
    and car_away
    beq :+
    lda terrain_mt + T_GROUND
    ldx tmp+6
    rts
:   lda sock_item,x
    cmp #$FF
    beq :+
    tax
    lda item_mt,x
    ldx tmp+6
    rts
:   lda #MT_SOCKET
    ldx tmp+6
    rts
.endproc

; A = a cell value -> A = its terrain flags (junk: 0, a barricade is
; solid, a build spot F_SOCK); X, Y kept
.proc cell_flags
    cmp #$80
    bcs spot
    cmp #T_ITEM
    bcs item
    stx tmp+6
    tax
    lda terrain_flags,x
    ldx tmp+6
    rts
item:
    cmp #T_ITEM + I_BARRICADE
    beq :+
    lda #0
    rts
:   lda #F_SOLID
    rts
spot:
    stx tmp+6
    and #$7F
    tax
    lda sock_build,x
    ldx tmp+6
    and car_away
    bne :+
    lda #F_SOCK
    rts
:   lda #0
    rts
.endproc

; X = the photo at cell A of screen scr, carry set; carry clear if none
.proc find_photo
    sta tmp+6
    ldx #NUM_ROM_PHOTOS - 1
:   lda photo_scr,x
    cmp scr
    bne :+
    lda photo_cell,x
    cmp tmp+6
    beq yes
:   dex
    bpl :--
    clc
    rts
yes:
    sec
    rts
.endproc

; the build spots on the camp screen (the better ones once they are open),
; and the shelter's door once it is built
.proc place_socks
    lda scr
    cmp #BUILD_SCR
    bne done
    lda quests
    and #Q_SHELTER
    beq :+
    lda #T_DOOR
    sta map + SHELTER_DOOR
:   ldx #0
:   lda sock_tier,x
    beq show
    lda quests
    and #Q_FIRST3
    cmp #Q_FIRST3
    bne next
show:
    ldy sock_cell,x
    txa
    ora #$80
    sta map,y
next:
    inx
    cpx #NUM_SOCKS
    bne :-
done:
    rts
.endproc

; ptr = screen A's cells in ROM
.proc rom_map
    tax
    lda scr_map_lo,x
    sta ptr
    lda scr_map_hi,x
    sta ptr+1
    rts
.endproc

; pixel X, Y -> X = the cell index, A = the cell; carry set when the
; point is outside the map (then A = a fence)
.proc cell_at
    cpy #MAP_TOP
    bcc out
    cpy #MAP_TOP + MAP_H * 16
    bcs out
    tya
    sec
    sbc #MAP_TOP
    and #$F0
    sta tmp+6
    txa
    lsr a
    lsr a
    lsr a
    lsr a
    ora tmp+6
    tax
    lda map,x
    clc
    rts
out:
    lda #T_FENCE
    sec
    rts
.endproc

; is pixel X, Y blocked? carry set = yes. X, Y kept
.proc solid_at
    stx tmp+4
    sty tmp+5
    jsr cell_at
    jsr cell_flags
    ldx tmp+4
    ldy tmp+5
    lsr a               ; F_SOLID into carry
    rts
.endproc

; is pixel X, Y of screen A blocked? (for walking into a screen) carry set = yes
.proc rom_solid
    jsr rom_flags
    lsr a
    rts
.endproc

; A = the terrain flags at pixel X, Y of screen A (from ROM); X, Y kept
.proc rom_flags
    stx tmp+4
    sty tmp+5
    jsr rom_map
    lda tmp+5
    sec
    sbc #MAP_TOP
    and #$F0
    sta tmp+6
    lda tmp+4
    lsr a
    lsr a
    lsr a
    lsr a
    ora tmp+6
    tay
    lda (ptr),y
    jsr cell_flags
    ldx tmp+4
    ldy tmp+5
    rts
.endproc

; ---------------------------------------------------------------- loading

; go to screen scr: its cells, its junk, its others, then draw it. The
; inside of the shelter is kept as it was left (sh_map).
.proc load_screen
    lda map_scr         ; leaving the shelter: keep it
    cmp #SHELTER_SCR
    bne :++
    ldx #MAP_W * MAP_H - 1
:   lda map,x
    sta sh_map,x
    dex
    cpx #$FF
    bne :-
    lda #1
    sta sh_saved
:   lda scr
    sta map_scr
    lda scr
    jsr rom_map
    lda #0
    sta tmp             ; junk letter number
    ldy #0
loop:
    lda (ptr),y
    cmp #T_ITEM
    bcc store
    ldx tmp
    inc tmp
    cpx #8
    bcs high
    lda bit_mask,x
    ldx scr
    and picked_lo,x
    jmp test
high:
    lda bit_mask-8,x
    ldx scr
    and picked_hi,x
test:
    beq keep
    lda #T_GROUND
    jmp store
keep:
    lda (ptr),y
    cmp #T_ITEM + I_PHOTO   ; a photo found before stays found
    bne store
    sty tmp+1
    tya
    jsr find_photo
    ldy tmp+1
    lda bit_mask,x
    and photos
    beq :+
    lda #T_GROUND
    bne store
:   lda #T_ITEM + I_PHOTO
store:
    sta map,y
    cmp #T_BED
    bne :+
    tya                 ; remember the mattress for the morning
    asl a
    asl a
    asl a
    asl a
    sta bed_x
    tya
    and #$F0
    clc
    adc #MAP_TOP
    sta bed_y
:   iny
    cpy #MAP_W * MAP_H
    bne loop
    jsr shelter_cells
    jsr place_socks
    jsr spawn_actors
    jmp draw_screen
.endproc

bit_mask: .byte $01, $02, $04, $08, $10, $20, $40, $80

; the shelter: as you left it; the loose junk wall gone once it is better
.proc shelter_cells
    lda scr
    cmp #SHELTER_SCR
    bne done
    lda sh_saved
    beq loose
    ldx #MAP_W * MAP_H - 1
:   lda sh_map,x
    sta map,x
    dex
    cpx #$FF
    bne :-
loose:
    lda quests
    and #Q_BSHELTER
    beq done
    ldx #MAP_W * MAP_H - 1
:   lda map,x
    cmp #T_LOOSE
    bne :+
    lda #T_GROUND
    sta map,x
:   dex
    cpx #$FF
    bne :--
done:
    rts
.endproc

.segment "BSS"
sh_map: .res MAP_W * MAP_H
.segment "CODE"

; draw the screen from map (the actors and junk stay as they are)
.proc draw_screen
    jsr ppu_off
    lda #1
    jsr clear_screen
    jsr make_attr
    bit PPUSTATUS
    lda #$20            ; tile row 4 = map row 0
    sta PPUADDR
    lda #$80
    sta PPUADDR
    ldy #0              ; first cell of the row
rows:
    ldx #MAP_W
top:
    lda map,y
    jsr cell_mt
    sty tmp
    tay
    lda mt_t0,y
    sta PPUDATA
    lda mt_t1,y
    sta PPUDATA
    ldy tmp
    iny
    dex
    bne top
    tya
    sec
    sbc #MAP_W
    tay
    ldx #MAP_W
bottom:
    lda map,y
    jsr cell_mt
    sty tmp
    tay
    lda mt_t2,y
    sta PPUDATA
    lda mt_t3,y
    sta PPUDATA
    ldy tmp
    iny
    dex
    bne bottom
    cpy #MAP_W * MAP_H
    bne rows
    lda #$23            ; the attributes
    sta PPUADDR
    lda #$C0
    sta PPUADDR
    ldx #0
:   lda attr,x
    sta PPUDATA
    inx
    cpx #64
    bne :-
    jsr hud_draw_all
    jsr draw_sprites
    jsr ppu_on
    lda #SONG_DUMP
    jmp music_play
.endproc

; the attribute table from map: the status bar uses BG1 (white text)
.proc make_attr
    ldx #0
    lda #$55
:   sta attr,x
    inx
    cpx #8
    bne :-
    lda #0
:   sta attr,x
    inx
    cpx #64
    bne :-
    ldy #0
:   jsr cell_attr
    iny
    cpy #MAP_W * MAP_H
    bne :-
    rts
.endproc

; put cell Y's palette into attr. Returns X = the attribute byte's
; index. Y kept.
.proc cell_attr
    lda map,y
    jsr cell_mt
    tax
    lda mt_pal,x
    sta tmp+2           ; palette 0-3
    tya                 ; quadrant: bottom half (row is odd) +2, right half +1
    and #$10
    lsr a
    lsr a
    lsr a
    sta tmp+1
    tya
    and #1
    ora tmp+1
    tax
    lda quad_clear,x
    sta tmp+1
    lda tmp+2
    cpx #0
    beq :++
:   asl a
    asl a
    dex
    bne :-
:   sta tmp+2           ; the palette moved into its quadrant
    tya                 ; attribute row = (cell row + 2) / 2
    lsr a
    lsr a
    lsr a
    lsr a
    clc
    adc #2
    lsr a
    asl a
    asl a
    asl a
    sta tmp+3
    tya
    and #$0F
    lsr a
    ora tmp+3
    tax
    lda attr,x
    and tmp+1
    ora tmp+2
    sta attr,x
    rts
.endproc
quad_clear: .byte $FC, $F3, $CF, $3F

; change cell X to A, on screen too (rendering on)
.proc set_cell
    sta map,x
    stx tmp+7
    txa
    tay
    jsr cell_attr       ; X = the attribute byte
    lda attr,x
    pha
    txa
    clc
    adc #$C0
    sta vaddr
    lda #$23
    sta vaddr+1
    lda #1
    jsr vb_open
    pla
    sta vbuf,x
    inx
    jsr vb_close
    ; the 4 tiles: name table row = (cell row + 2) * 2, column = col * 2
    lda tmp+7
    lsr a
    lsr a
    lsr a
    clc
    adc #4              ; ((row + 2) * 2) = row*2 + 4 ... (cell >> 4) * 2 = cell >> 3
    and #$FE
    sta tmp+3
    lda tmp+7
    and #$0F
    asl a
    sta tmp+2
    ldy tmp+2
    lda tmp+3
    jsr set_vaddr
    ldx tmp+7
    lda map,x
    jsr cell_mt
    sta tmp+1
    lda #2
    jsr vb_open
    ldy tmp+1
    lda mt_t0,y
    sta vbuf,x
    lda mt_t1,y
    sta vbuf+1,x
    inx
    inx
    jsr vb_close
    lda vaddr
    clc
    adc #32
    sta vaddr
    bcc :+
    inc vaddr+1
:   lda #2
    jsr vb_open
    ldy tmp+1
    lda mt_t2,y
    sta vbuf,x
    lda mt_t3,y
    sta vbuf+1,x
    inx
    inx
    jmp vb_close
.endproc

; the junk in cell X was picked up: remember it if it is a junk letter of
; the screen (junk dropped by others is not)
.proc mark_picked
    stx tmp+7
    lda scr
    jsr rom_map
    ldy tmp+7
    lda (ptr),y
    cmp #T_ITEM
    bcc done
    ldx #0              ; count the junk letters before it
    ldy #0
:   cpy tmp+7
    beq found
    lda (ptr),y
    cmp #T_ITEM
    bcc :+
    inx
:   iny
    bne :--
found:
    ldy scr
    cpx #8
    bcs high
    lda bit_mask,x
    ora picked_lo,y
    sta picked_lo,y
    rts
high:
    lda bit_mask-8,x
    ora picked_hi,y
    sta picked_hi,y
done:
    rts
.endproc

; the garbage truck: all junk comes back
.proc new_junk
    lda #0
    ldx #31
:   sta picked_lo,x
    sta picked_hi,x
    dex
    bpl :-
    rts
.endproc
