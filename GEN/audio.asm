; Load the audio probe into Z80 RAM and give the Z80 control of its bus.
        org     0
        dc.l    $fffffc,start
        org     $100
        dc.b    "SEGA MEGA DRIVE "
        org     $1f0
        dc.b    "U"
        org     $200
start:
        move.w  #$2700,sr
        move.w  #$0100,$a11100
        move.w  #$0100,$a11200
grant:  btst    #0,$a11100
        bne.s   grant
        clr.l   $a01f10
        lea     z80Code(pc),a0
        lea     $a00000,a1
        move.w  #z80End-z80Code-1,d0
upload: move.b  (a0)+,(a1)+
        dbra    d0,upload
        move.w  #0,$a11200
        move.w  #$0100,$a11200
        move.w  #0,$a11100

        include "audio-display.asm"

z80Code:
        incbin  "audio-z80.bin"
z80End:
        org     $8800
        dc.b    $5a,0
        end
