; Sound: effects on pulse 2 and the music player (taken from G-HOST).
;
; Effects only touch $4004-$4007 (pulse 2); they are SFX in config.py,
; made into build/sfx.inc by tools/sfx.py.
; The songs (MUSIC_* in config.py, build/music.inc by tools/music.py) use
; pulse 1 for the tune, the triangle for the bass and the noise channel for
; drum hits. A song is a list of patterns (mu_orders: pattern, transpose;
; $FF = loop to the index after it). A pattern is rows: a control byte
; (bit 7 = a pulse note follows, bit 6 = a triangle note, bit 5 = a drum;
; bits 0-4 = steps until the next row), then those bytes; 0 ends the
; pattern. Note bytes index mu_note_lo/hi, 0 = silence; a drum byte is
; volume << 4 | noise pitch.
; The real music will come from FamiTracker later (see README.txt).

.segment "CODE"

.proc sound_init
    lda #$0F            ; pulse 1, pulse 2, triangle, noise on
    sta $4015
    lda #$08            ; pulse 2 sweep off
    sta $4005
    lda #$30            ; silent
    sta $4004
    lda #0
    sta snd_on
    lda #$FF            ; no song yet, so the first music_play starts one
    sta song
    rts
.endproc

; start effect A (cuts off the one playing); X, Y kept
.proc sfx
    sta snd_tmp
    txa
    pha
    tya
    pha
    ldx snd_tmp
    lda #0
    sta snd_on          ; keep the NMI away while setting up
    lda sfx_tab_lo,x
    sta snd_ptr
    lda sfx_tab_hi,x
    sta snd_ptr+1
    lda #$FF
    sta snd_hi
    jsr next_note
    pla
    tay
    pla
    tax
    rts
.endproc

; load the next note of the effect, or stop at the end
.proc next_note
    ldy #0
    lda (snd_ptr),y
    bne :+
    sta snd_on
    lda #$30
    sta $4004
    rts
:   sta snd_left
    iny
    lda (snd_ptr),y
    pha
    and #$F0
    sta snd_env
    pla
    and #$0F
    sta snd_vol
    iny
    lda (snd_ptr),y
    sta snd_decay
    iny
    lda (snd_ptr),y
    sta snd_per
    iny
    lda (snd_ptr),y
    sta snd_per+1
    iny
    lda (snd_ptr),y
    sta snd_slide
    lda #0
    sta snd_dcount
    lda snd_ptr
    clc
    adc #6
    sta snd_ptr
    bcc :+
    inc snd_ptr+1
:   lda #1
    sta snd_on
    rts
.endproc

; called once per frame from the NMI
.proc sfx_update
    lda snd_on
    beq done
    lda snd_env
    ora snd_vol
    sta $4004
    lda snd_per
    sta $4006
    lda snd_per+1
    cmp snd_hi          ; writing $4007 restarts the wave, so only on change
    beq :+
    sta snd_hi
    sta $4007
:
    lda snd_decay       ; volume envelope
    beq slide
    inc snd_dcount
    lda snd_dcount
    cmp snd_decay
    bcc slide
    lda #0
    sta snd_dcount
    lda snd_vol
    beq slide
    dec snd_vol
slide:
    lda snd_slide       ; pitch slide, signed
    beq count
    bmi down
    clc
    adc snd_per
    sta snd_per
    bcc count
    inc snd_per+1
    lda snd_per+1
    cmp #8
    bcc count
    lda #7
    sta snd_per+1
    lda #$FF
    sta snd_per
    bne count
down:
    clc
    adc snd_per
    sta snd_per
    bcs count
    dec snd_per+1
    bpl count
    lda #0
    sta snd_per+1
    lda #8
    sta snd_per
count:
    dec snd_left
    bne done
    jmp next_note
done:
    rts
.endproc

; A = song number (SONG_* in music.inc). The song already playing goes on.
; X, Y kept
.proc music_play
    cmp song
    beq out
    sta song
    txa
    pha
    tya
    pha
    jsr go
    pla
    tay
    pla
    tax
out:
    rts
go:
    lda #0              ; stop the song playing
    sta mu_on
    lda #$30
    sta $4000
    sta $400C
    lda #$80            ; triangle: linear counter 0
    sta $4008
    sta $400B
    ldx song
    lda mu_first,x
    cmp #$FF
    beq done            ; no notes: silence
    sta mu_bar
    jsr mu_next_pat
    lda #0
    sta mu_vol
    sta hat_vol
    lda #$08            ; pulse 1 sweep off
    sta $4001
    lda #1
    sta mu_t
    sta mu_step
    sta mu_on
done:
    rts
.endproc

; called once per frame from the NMI
.proc music_update
    lda mu_on
    bne :+
    rts
:   jmp mu2_update
.endproc

; the next pattern of the song: mu_ptr, mu_tr; X, Y changed
.proc mu_next_pat
    ldx mu_bar
    lda mu_orders,x
    cmp #$FF
    bne :+
    lda mu_orders+1,x   ; the end: loop
    tax
    lda mu_orders,x
:   tay
    lda mu_orders+1,x
    sta mu_tr
    inx
    inx
    stx mu_bar
    lda mu_pat_lo,y
    sta mu_ptr
    lda mu_pat_hi,y
    sta mu_ptr+1
    rts
.endproc

; the next byte of the pattern; sets Z for 0; Y changed
.proc mu_byte
    ldy #0
    lda (mu_ptr),y
    inc mu_ptr
    bne :+
    inc mu_ptr+1
:   ora #0
    rts
.endproc

; the level music, once per frame (from music_update)
.proc mu2_update
    dec mu_t
    bne to_ring
    ldx song
    lda mu_speed_tab,x
    sta mu_t
    dec mu_step
    beq row
to_ring:
    jmp ring
row:
    jsr mu_byte
    bne :+
    jsr mu_next_pat     ; the end of the pattern
    jmp row
:   tax                 ; X = the control byte
    and #$1F
    sta mu_step
    txa
    asl a
    tax
    bcc tri
    jsr mu_byte         ; a tune note on pulse 1
    beq p_rest
    clc
    adc mu_tr
    tay
    lda mu_note_lo,y
    sta mu_plo
    sta $4002
    lda mu_note_hi,y
    sta $4003
    ldy song
    lda mu_vol_tab,y
p_rest:
    sta mu_vol
    lda #0
    sta mu_dc
    sta mu_age
tri:
    txa
    asl a
    tax
    bcc drum
    jsr mu_byte         ; a bass note on the triangle
    beq t_rest
    clc
    adc mu_tr
    tay
    lda #$FF
    sta $4008
    lda mu_note_lo,y
    sta $400A
    lda mu_note_hi,y
    sta $400B
    jmp drum
t_rest:
    sta $400B           ; A = 0: reload the linear counter ...
    sta $4008           ; ... with 0
drum:
    txa
    asl a
    bcc ring
    jsr mu_byte         ; a drum hit on the noise channel
    tay
    lsr a
    lsr a
    lsr a
    lsr a
    sta hat_vol
    tya
    and #$0F
    sta $400E
    lda #$08
    sta $400F
ring:
    ldx song
    lda mu_decay_tab,x  ; the tune note dies away to the song's floor
    beq vib
    inc mu_dc
    lda mu_dc
    cmp mu_decay_tab,x
    bcc vib
    lda #0
    sta mu_dc
    lda mu_vol
    cmp mu_floor_tab,x
    beq vib
    bcc vib
    dec mu_vol
vib:
    lda mu_vol
    ora mu_duty_tab,x
    sta $4000
    lda mu_vib_tab,x    ; vibrato on notes held past 20 frames
    beq hats
    lda mu_age
    cmp #20
    bcs :+
    inc mu_age
    bcc hats
:   lda nmi_count
    and #$0C
    cmp #$04
    beq up
    cmp #$0C
    beq down
    lda mu_plo
    jmp set
up: lda mu_plo
    clc
    adc mu_vib_tab,x
    bcc set
    bcs hats            ; would cross a page of periods: skip
down:
    lda mu_plo
    sec
    sbc mu_vib_tab,x
    bcc hats
set:
    sta $4002
hats:
    lda hat_vol
    ora #$30
    sta $400C
    lda hat_vol
    beq done
    dec hat_vol
done:
    rts
.endproc


.segment "RODATA"
.include "../build/sfx.inc"
.include "../build/music.inc"

.segment "CODE"
