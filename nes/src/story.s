; Title, intro, the photo scraps (memories), passing out, pause and the
; ending. The words are in config.py.

.segment "CODE"

.proc show_title
    lda #<page_title
    sta ptr
    lda #>page_title
    sta ptr+1
    lda #<start_intro
    sta text_next
    lda #>start_intro
    sta text_next+1
    lda #SONG_TITLE
    jsr show_text
    lda #ST_TITLE       ; the menu: 1 PLAYER / 2 PLAYERS
    sta state
    jmp title_arrow
.endproc

.proc title_frame
    lda msg_t
    beq :+
    dec msg_t
    rts
:   lda pad_new
    and #PAD_UP | PAD_DOWN | PAD_SELECT
    beq :+
    lda two_p
    eor #1
    sta two_p
    lda #SFX_MENU
    jsr sfx
    jmp title_arrow
:   lda pad_new
    and #PAD_A | PAD_START
    beq :+
    lda #SFX_MENU
    jsr sfx
    jmp start_intro
:   rts
.endproc

; the arrow in front of 1 PLAYER or 2 PLAYERS
.proc title_arrow
    lda #TITLE_MENU_ROW
    sta tmp+5
    ldx two_p
    lda arrow1,x
    ldy #TITLE_MENU_COL
    jsr vb_char
    inc tmp+5
    ldx two_p
    lda arrow2,x
    ldy #TITLE_MENU_COL
    jmp vb_char
.endproc
arrow1: .byte '>', ' '
arrow2: .byte ' ', '>'

.proc start_intro
    jsr random          ; the time you waited on the title stirs the dice
    lda nmi_count
    eor rng
    sta rng
    lda #<page_intro
    sta ptr
    lda #>page_intro
    sta ptr+1
    lda #<new_game
    sta text_next
    lda #>new_game
    sta text_next+1
    lda #$FF
    jmp show_text
.endproc

; a photo scrap: the next memory comes back
.proc show_memory
    ldx memories
    cpx #NUM_MEMORIES
    bcc :+
    rts
:   inc memories
    lda mem_lo,x
    sta ptr
    lda mem_hi,x
    sta ptr+1
    lda #SFX_MEMORY
    jsr sfx
    lda #<after_memory
    sta text_next
    lda #>after_memory
    sta text_next+1
    lda #SONG_NIGHT
    jmp show_text
.endproc

.proc after_memory
    lda memories        ; all of them: the ending
    cmp #NUM_MEMORIES
    bne :+
    jmp show_ending
:   jmp back_to_world
.endproc

; no hearts left: wake up at the camp, without the junk
.proc pass_out
    lda #SFX_DOWN
    jsr sfx
    lda #0
    sta carry_n
    lda #<tired_out
    sta both_fn
    lda #>tired_out
    sta both_fn+1
    jsr for_both
    lda #<page_pass_out
    sta ptr
    lda #>page_pass_out
    sta ptr+1
    lda #<wake_at_camp
    sta text_next
    lda #>wake_at_camp
    sta text_next+1
    lda #SONG_NIGHT
    jmp show_text
.endproc

.proc wake_at_camp
    lda #0
    sta driving
    lda #START_SCREEN
    sta scr
    lda #START_X
    sta px
    lda #START_Y
    sta py
    jsr place_other
    lda #60
    sta hurt_t
    sta p2_save + (hurt_t - px)
    jmp enter_world
.endproc

; after passing out: hearts back, half the fuel (for_both)
.proc tired_out
    jsr revive
    lda #FUEL_MAX / 2
    sta fuel
    lda #0              ; the junk in your hands is lost (the weapon stays)
    sta carry_n
    rts
.endproc

; START: the quests page
.proc pause_game
    lda #ST_PAUSE
    sta state
    jsr ppu_off
    lda #0
    jsr clear_screen
    lda #<str_quests
    sta ptr
    lda #>str_quests
    sta ptr+1
    lda #3
    ldy #11
    jsr print_at
    jsr msg_clear
    jsr stri
    .byte " MEMORIES FOUND: ", 0
    lda memories
    jsr msg_num
    jsr stri
    .byte " OF ", 0
    lda #NUM_MEMORIES
    jsr msg_num
    lda #6
    jsr msg_row_out
    lda #0
    sta cur             ; the quest
    lda #9
    sta row
:   jsr quest_row
    inc cur
    inc row
    lda cur
    cmp #3
    bne :-
    inc row
    lda quests
    and #Q_FIRST3
    cmp #Q_FIRST3
    beq better
    lda #<str_q_locked
    sta ptr
    lda #>str_q_locked
    sta ptr+1
    lda row
    ldy #2
    jsr print_at
    jmp hints
better:
:   jsr quest_row
    inc cur
    inc row
    lda cur
    cmp #6
    bne :-
hints:
    ldx #0
:   stx cur_old
    lda q_hint_lo,x
    sta ptr
    lda q_hint_hi,x
    sta ptr+1
    txa
    clc
    adc #18
    ldy #2
    jsr print_at
    ldx cur_old
    inx
    cpx #Q_HINTS
    bne :-
    jmp ppu_on
.endproc

; quest cur on row row: [X] done or [ ] not yet
.proc quest_row
    jsr msg_clear
    ldx cur
    lda bit_mask,x
    and quests
    beq :+
    jsr stri
    .byte "  ] ", 0
    jmp :++
:   jsr stri
    .byte "  [ ", 0
:   ldx cur
    lda quest_lo,x
    sta ptr
    lda quest_hi,x
    sta ptr+1
    jsr msg_str
    lda row
    jmp msg_row_out
.endproc

.proc pause_frame
    lda pad_new
    and #PAD_START | PAD_B
    beq :+
    lda #SFX_MENU
    jsr sfx
    jmp back_to_world
:   rts
.endproc

str_quests:   .byte "QUESTS", 0
str_q_locked: .byte "DO ALL 3 FOR BETTER QUESTS", 0
q_hint_lo: .lobytes str_qh0, str_qh1, str_qh2, str_qh3, str_qh4, str_qh5, str_qh6
q_hint_hi: .hibytes str_qh0, str_qh1, str_qh2, str_qh3, str_qh4, str_qh5, str_qh6
Q_HINTS = 7
str_qh0: .byte "THE SHELTER AND THE CAR ARE", 0
str_qh1: .byte "BUILT AT THE CAMP: STAND ON", 0
str_qh2: .byte "A SPOT, A PUTS IN YOUR BEST", 0
str_qh3: .byte "JUNK OF THAT SHAPE.", 0
str_qh4: .byte "THE WEAPON: ON THE TARP.", 0
str_qh5: .byte "", 0
str_qh6: .byte "START BACK", 0

.proc show_ending
    lda #<page_ending
    sta ptr
    lda #>page_ending
    sta ptr+1
    lda #<the_end
    sta text_next
    lda #>the_end
    sta text_next+1
    lda #SONG_TITLE
    jmp show_text
.endproc

.proc the_end
    lda #ST_END
    sta state
    rts
.endproc

; the end: Start goes back to the title
.proc end_frame
    lda pad_new
    and #PAD_START
    beq :+
    jmp show_title
:   rts
.endproc
