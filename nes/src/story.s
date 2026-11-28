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
    jmp show_text
.endproc

.proc title_frame
    rts
.endproc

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
    cpx #3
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
    lda car_parts
    cmp #ALL_PARTS
    bne :+
    lda memories
    cmp #3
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
    sta sick
    sta dizzy
    sta greasy
    sta swing_t
    lda #HP_MAX
    sta hp
    lda #FUEL_MAX / 2
    sta fuel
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
    lda #START_SCREEN
    sta scr
    lda #START_X
    sta px
    lda #START_Y
    sta py
    lda #60
    sta hurt_t
    jmp enter_world
.endproc

.proc pause_game
    lda #ST_PAUSE
    sta state
    jsr msg_clear
    jsr stri
    .byte "PAUSED  MEMORIES ", 0
    lda memories
    jsr msg_num
    jsr stri
    .byte "/3  CAR ", 0
    jsr count_parts
    jsr msg_num
    jsr stri
    .byte "/", 0
    lda #NUM_PARTS
    jsr msg_num
    lda hud_dirty
    ora #2
    sta hud_dirty
    lda #0
    sta msg_t
    jmp hud_update
.endproc

.proc pause_frame
    lda pad_new
    and #PAD_START
    beq :+
    lda #ST_PLAY
    sta state
    jsr screen_msg
:   jmp hud_update
.endproc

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
