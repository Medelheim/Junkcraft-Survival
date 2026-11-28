; The mattress at the camp: give Junkman a job for the night and he does
; the best he can with the junk you carry and the chicken you have.
; Each bucket of chicken is HOURS_PER_BUCKET hours of work; without
; chicken he works HOURS_HUNGRY hours, then naps. The car is built one
; part an hour (CAR_PARTS in config.py) and the parts stay at the camp
; from night to night. In the morning the garbage truck has brought new
; junk.
;
; On the NES the night passes at once. In the PC game this is real time.

JOB_CAR   = 0
JOB_JEWEL = 1
JOB_SLEEP = 2
JOB_NOT   = 3
BED_ROW   = 14

.segment "CODE"

.proc enter_bed
    lda #0
    sta cur
    jsr ppu_off
    lda #1
    jsr clear_screen
    ldx #0
:   stx cur_old
    lda bed_lines_lo,x
    sta ptr
    lda bed_lines_hi,x
    sta ptr+1
    lda bed_rows,x
    ldy #2
    jsr print_at
    ldx cur_old
    inx
    cpx #BED_LINES
    bne :-
    jsr msg_clear       ; what you have
    jsr stri
    .byte " JUNK ", 0
    lda carry_n
    jsr msg_num
    jsr stri
    .byte "   CHICKEN ", 0
    lda chicken
    jsr msg_num
    lda #10
    jsr msg_row_out
    jsr msg_clear
    jsr stri
    .byte " THE CAR: ", 0
    jsr count_parts
    jsr msg_num
    jsr stri
    .byte " OF ", 0
    lda #NUM_PARTS
    jsr msg_num
    jsr stri
    .byte " PARTS BUILT", 0
    lda #11
    jsr msg_row_out
    lda #'>'
    ldx #0
    jsr bed_cursor_direct
    jsr ppu_on
    lda #ST_BED
    sta state
    rts
.endproc

bed_lines_lo: .lobytes str_bed0, str_bed1, str_bed2, str_bed3, str_job0, str_job1, str_job2, str_job3, str_bed4
bed_lines_hi: .hibytes str_bed0, str_bed1, str_bed2, str_bed3, str_job0, str_job1, str_job2, str_job3, str_bed4
bed_rows:     .byte 3, 5, 6, 7, BED_ROW, BED_ROW+1, BED_ROW+2, BED_ROW+3, 20
BED_LINES = 9
str_bed0: .byte "        THE MATTRESS", 0
str_bed1: .byte "LEAVE JUNKMAN A JOB FOR THE", 0
str_bed2: .byte "NIGHT. HE DOES WHAT HE CAN", 0
str_bed3: .byte "WITH YOUR JUNK AND CHICKEN.", 0
str_job0: .byte "  BUILD THE CAR", 0
str_job1: .byte "  MAKE JEWELLERY", 0
str_job2: .byte "  JUST SLEEP", 0
str_job3: .byte "  NOT YET", 0
str_bed4: .byte "A CHOOSE      B NOT YET", 0

; the cursor A at job X, rendering off
.proc bed_cursor_direct
    pha
    txa
    clc
    adc #BED_ROW
    ldy #3
    jsr set_vaddr
    bit PPUSTATUS
    lda vaddr+1
    sta PPUADDR
    lda vaddr
    sta PPUADDR
    pla
    sta PPUDATA
    rts
.endproc

.proc bed_cursor_vb
    pha
    lda cur
    clc
    adc #BED_ROW
    sta tmp+5
    pla
    ldy #3
    jmp vb_char
.endproc

.proc bed_frame
    lda pad_new
    and #PAD_B
    beq :+
    jmp back_to_world
:   lda pad_new
    and #PAD_UP
    beq :+
    lda cur
    beq :+
    lda #' '
    jsr bed_cursor_vb
    dec cur
    lda #'>'
    jsr bed_cursor_vb
    lda #SFX_MENU
    jsr sfx
:   lda pad_new
    and #PAD_DOWN
    beq :+
    lda cur
    cmp #JOB_NOT
    beq :+
    lda #' '
    jsr bed_cursor_vb
    inc cur
    lda #'>'
    jsr bed_cursor_vb
    lda #SFX_MENU
    jsr sfx
:   lda pad_new
    and #PAD_A
    beq done
    lda cur
    cmp #JOB_NOT
    bne :+
    jmp back_to_world
:   sta job
    jmp the_night
done:
    rts
.endproc

; A = how many car parts are built
.proc count_parts
    lda car_parts
    ldx #0
:   lsr a
    bcc :+
    inx
:   cmp #0
    bne :--
    txa
    rts
.endproc

; ---------------------------------------------------------------- the night

.proc the_night
    jsr ppu_off
    lda #2
    jsr clear_screen
    lda #<str_night
    sta ptr
    lda #>str_night
    sta ptr+1
    lda #2
    ldy #2
    jsr print_at
    lda #4
    sta row
    lda #NIGHT_START
    sta clock
    lda #NIGHT_HOURS
    sta hours
    lda #0
    sta work
    sta hungry
    sta num             ; things made
    lda job
    cmp #JOB_SLEEP
    bne hour
    jsr log_time
    jsr stri
    .byte "FALLS ASLEEP AT ONCE.", 0
    jsr log_line
    jmp morning
hour:
    lda hours
    bne :+
    jmp morning
:   lda work
    beq :+
    jmp do_work
:
    lda chicken         ; something to eat first
    beq :+
    dec chicken
    lda #HOURS_PER_BUCKET
    sta work
    jsr log_time
    jsr stri
    .byte "EATS A CHICKEN BUCKET.", 0
    jsr log_line
    jmp :+++
:   lda hungry
    bne :+
    inc hungry
    lda #HOURS_HUNGRY
    sta work
    jsr log_time
    jsr stri
    .byte "NO CHICKEN. WORKS ON.", 0
    jsr log_line
    jmp :++
:   jsr log_time
    jsr stri
    .byte "TOO HUNGRY. NAPS.", 0
    jsr log_line
    jmp morning
do_work:
:   lda job
    cmp #JOB_CAR
    bne :+
    jsr car_hour
    jmp :++
:   jsr jewel_hour
:   bcs :+              ; nothing left he can do
    jmp morning
:   dec hours
    dec work
    inc clock
    jmp hour
morning:
    lda #NIGHT_START + NIGHT_HOURS
    sta clock
    jsr log_time
    jsr stri
    .byte "THE GARBAGE TRUCK COMES!", 0
    jsr log_line
    inc row
    jsr result
    lda #<str_press_a
    sta ptr
    lda #>str_press_a
    sta ptr+1
    lda #27
    ldy #2
    jsr print_at
    jsr ppu_on
    lda #SONG_NIGHT
    jsr music_play
    lda #<good_morning
    sta text_next
    lda #>good_morning
    sta text_next+1
    lda #ST_TEXT
    sta state
    lda #30
    sta msg_t
    rts
.endproc

; what came of the night
.proc result
    jsr msg_clear
    lda job
    cmp #JOB_CAR
    beq car
    cmp #JOB_JEWEL
    beq jewel
    jsr stri
    .byte " YOU FEEL RESTED.", 0
    jmp log_line
jewel:
    jsr stri
    .byte " HE MADE ", 0
    lda num
    jsr msg_num
    jsr stri
    .byte " NECKLACE(S).", 0
    jmp log_line
car:
    lda car_parts
    cmp #ALL_PARTS
    bne parts
    jsr stri
    .byte " THE CAR IS DONE! IT RUNS!", 0
    jsr log_line
    lda memories
    cmp #3
    beq :+
    jsr msg_clear
    lda #' '
    sta msg_buf
    inc msg_i
    lda #<str_car_not_yet
    sta ptr
    lda #>str_car_not_yet
    sta ptr+1
    jsr msg_str
    jmp log_line
:   rts
parts:
    jsr stri
    .byte " THE CAR: ", 0
    jsr count_parts
    jsr msg_num
    jsr stri
    .byte " OF ", 0
    lda #NUM_PARTS
    jsr msg_num
    jsr stri
    .byte " PARTS.", 0
    jsr log_line
    jsr msg_clear       ; the first part still missing, and its shape
    jsr stri
    .byte " IT NEEDS A ", 0
    ldx #0
:   lda bit_mask,x
    and car_parts
    beq :+
    inx
    bne :-
:   stx tmp+2
    lda part_lo,x
    sta ptr
    lda part_hi,x
    sta ptr+1
    jsr msg_str
    jsr stri
    .byte " (", 0
    ldx tmp+2
    lda part_shape,x
    jsr shape_name
    jsr msg_str
    jsr stri
    .byte ")", 0
    jmp log_line
.endproc

; ptr = the name of the first shape in bits A
.proc shape_name
    ldx #0
:   lsr a
    bcs :+
    inx
    bne :-
:   lda shape_lo,x
    sta ptr
    lda shape_hi,x
    sta ptr+1
    rts
.endproc

; one hour on the car: the first part that some junk can be; carry set
; if he built something
.proc car_hour
    ldx #0
part:
    lda bit_mask,x
    and car_parts
    bne next
    stx tmp+2           ; the part
    lda part_shape,x
    jsr find_shape
    bcs build
    ldx tmp+2
next:
    inx
    cpx #NUM_PARTS
    bne part
    jsr log_time
    jsr stri
    .byte "NO USEFUL JUNK LEFT.", 0
    jsr log_line
    clc
    rts
build:
    stx tmp+3           ; the slot
    ldy tmp+2
    lda bit_mask,y
    ora car_parts
    sta car_parts
    jsr log_time
    ldx tmp+2
    lda part_lo,x
    sta ptr
    lda part_hi,x
    sta ptr+1
    jsr msg_str
    lda #15             ; the junk it was, in a column
    sta msg_i
    ldx tmp+3
    lda carry,x
    jsr msg_item
    ldx tmp+3
    jsr drop_slot
    jsr log_line
    sec
    rts
.endproc

; X = a carried thing with a shape of A: one that is only that shape if
; there is one, else any. carry set if found
.proc find_shape
    sta tmp+4
    ldx #0
:   cpx carry_n
    bcs any
    ldy carry,x
    lda item_shape,y
    cmp tmp+4
    beq yes
    inx
    bne :-
any:
    ldx #0
:   cpx carry_n
    bcs no
    ldy carry,x
    lda item_shape,y
    and tmp+4
    bne yes
    inx
    bne :-
no:
    clc
    rts
yes:
    sec
    rts
.endproc

; one hour of jewellery: a shiny thing and a binding make a necklace
.proc jewel_hour
    ldx #0              ; something shiny that isn't jewellery already
:   cpx carry_n
    bcs none
    ldy carry,x
    cpy #I_NECKLACE
    beq :+
    cpy #I_CROWN
    beq :+
    lda item_shape,y
    and #SH_SHINY
    bne shiny
:   inx
    bne :--
shiny:
    stx tmp+2
    ldx #0              ; something to bind it with
:   cpx carry_n
    bcs none
    cpx tmp+2
    beq :+
    ldy carry,x
    cpy #I_NECKLACE
    beq :+
    lda item_shape,y
    and #SH_BIND
    bne bind
:   inx
    bne :--
none:
    jsr log_time
    jsr stri
    .byte "NOTHING LEFT TO MAKE.", 0
    jsr log_line
    clc
    rts
bind:
    stx tmp+3
    jsr log_time
    jsr stri
    .byte "NECKLACE: ", 0
    ldx tmp+2
    lda carry,x
    jsr msg_item
    lda tmp+2           ; the later slot first, so the other stays put
    cmp tmp+3
    bcc :+
    tax
    jsr drop_slot
    ldx tmp+3
    jsr drop_slot
    jmp :++
:   ldx tmp+3
    jsr drop_slot
    ldx tmp+2
    jsr drop_slot
:   ldx carry_n
    lda #I_NECKLACE
    sta carry,x
    inc carry_n
    inc num
    jsr log_line
    sec
    rts
.endproc

; msg_buf = the clock: " 8PM " (the log line goes on from column 6)
.proc log_time
    jsr msg_clear
    lda clock
    cmp #24
    bcc :+
    sbc #24
:   pha                 ; 0-23
    cmp #12
    bcc :+
    sbc #12
:   cmp #0
    bne :+
    lda #12
:   cmp #10
    bcs :+
    inc msg_i
:   jsr msg_num
    pla
    cmp #12
    bcs pm
    lda #'A'
    bne :+
pm: lda #'P'
:   ldx msg_i
    sta msg_buf,x
    lda #'M'
    sta msg_buf+1,x
    lda #6
    sta msg_i
    rts
.endproc

; print msg_buf as the next line of the log (rendering off)
.proc log_line
    lda row
    cmp #25
    bcs :+
    jsr msg_row_out
    inc row
:   rts
.endproc

; A in the morning: all junk back, hearts back, maybe the ending
.proc good_morning
    jsr new_junk
    lda #<morning_p
    sta both_fn
    lda #>morning_p
    sta both_fn+1
    jsr for_both
    lda car_parts
    cmp #ALL_PARTS
    bne :+
    lda memories
    cmp #3
    bne :+
    jmp show_ending
:   lda bed_x
    sta px
    lda bed_y
    clc
    adc #12
    sta py
    lda #DIR_DOWN
    sta pdir
    jsr place_other
    jsr enter_world
    jsr sayi
    .byte "GOOD MORNING! NEW JUNK IS IN.", 0
    rts
.endproc

; hearts back; fuel full after a night's sleep, else half (for_both)
.proc morning_p
    jsr revive
    lda #FUEL_MAX / 2
    ldx job
    cpx #JOB_SLEEP
    bne :+
    lda #FUEL_MAX
:   sta fuel
    rts
.endproc

str_night:   .byte "THE NIGHT", 0
str_press_a: .byte "PRESS A", 0
