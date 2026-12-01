; SPDX-License-Identifier: GPL-3.0-or-later
; uvx --from pyz80==1.3.0 pyz80 --obj=fm-status-z80.bin fm-status.z80s
; ASM68K /p "fm-status.asm,fm-status.gen"
Z80Ram          equ     $a00000
Z80Bus          equ     $a11100
Z80Reset        equ     $a11200
Results         equ     Z80Ram+$1000
Done            equ     Results+8
PlaneA          equ     $c000
RowBytes        equ     128

        org     0
        dc.l    $ffff00,Start
        dcb.l   62,Halt
        dc.b    "SEGA MEGA DRIVE "
        dcb.b   $120-*,32
        dc.b    "FM STATUS READS"
        dcb.b   $150-*,32
        dc.b    "FM STATUS READS"
        dcb.b   $180-*,32
        dc.b    "GM 00000000-00"
        dc.w    0
        dc.b    "J               "
        dc.l    0,RomEnd-1,$ff0000,$ffffff
        dcb.b   $1f0-*,32
        dc.b    "JUE             "

Start:
        move.w  #$2700,sr
        move.b  $a10001,d0
        andi.b  #$0f,d0
        beq.s   Init
        move.l  #'SEGA',$a14000
Init:
        bsr     InitVdp
        bsr     LoadFont
        bsr     UploadZ80
        move.b  #0,Done
        move.w  #0,Z80Reset
        moveq   #31,d0
HoldReset:
        dbra    d0,HoldReset
        move.w  #$0100,Z80Reset
        move.w  #0,Z80Bus
; Allow the short Z80 program to finish before requesting its RAM.
        move.w  #$7fff,d0
WaitForSample:
        dbra    d0,WaitForSample
        bsr     RequestZ80
        cmpi.b  #$5a,Done
        bne     Error

        lea     Headers(pc),a2
        moveq   #(HeadersEnd-Headers)/6-1,d7
DrawHeaders:
        move.w  (a2)+,d0
        movea.l (a2)+,a0
        bsr     SetMapAddress
        bsr     DrawText
        dbra    d7,DrawHeaders
        lea     Results,a1
        move.w  #PlaneA+10*RowBytes+2*14,d6
        bsr.s   DrawRow
        addi.w  #3*RowBytes,d6
        bsr.s   DrawRow
Display:
        move.w  #$8144,(a5)
Halt:
        bra.s   Halt

DrawRow:
        move.w  d6,d0
        bsr     SetMapAddress
        moveq   #3,d1
DrawBit:
        moveq   #'0'-' ',d0
        add.b   (a1)+,d0
        move.w  d0,(a4)
        move.w  #0,(a4)
        move.w  #0,(a4)
        dbra    d1,DrawBit
        rts
Error:
        move.w  #PlaneA+10*RowBytes+4,d0
        bsr     SetMapAddress
        lea     ErrorText(pc),a0
        bsr     DrawText
        bra.s   Display

RequestZ80:
        move.w  #$0100,Z80Bus
        move.w  #$ffff,d0
WaitForGrant:
        btst    #0,Z80Bus
        dbeq    d0,WaitForGrant
        bne     Error
        rts

UploadZ80:
        move.w  #0,Z80Reset
        move.w  #$0100,Z80Bus
        move.w  #$0100,Z80Reset
        bsr.s   RequestZ80
        lea     Z80Code(pc),a0
        lea     Z80Ram,a1
        move.w  #Z80CodeEnd-Z80Code-1,d0
CopyZ80:
        move.b  (a0)+,(a1)+
        dbra    d0,CopyZ80
        rts

InitVdp:
        lea     $c00000,a4
        lea     4(a4),a5
        lea     8(a4),a6
        lea     Registers(pc),a0
        moveq   #(RegistersEnd-Registers)/2-1,d0
SetRegister:
        move.w  (a0)+,(a5)
        dbra    d0,SetRegister
        move.l  #$40000000,(a5)
        move.w  #$7fff,d0
        moveq   #0,d1
ClearVram:
        move.w  d1,(a4)
        dbra    d0,ClearVram
        move.l  #$40000010,(a5)
        move.l  d1,(a4)
        move.l  #$c0000000,(a5)
        move.l  #$02000eee,(a4)
        rts
Registers:
        dc.w    $8004,$8104,$8230,$833c,$8407,$857c,$8600,$8700
        dc.w    $8800,$8900,$8aff,$8b00,$8c00,$8d3e,$8e00,$8f02
        dc.w    $9001,$9100,$9200
RegistersEnd:
        include "vdp-text.asm"
Headers:
        dc.w    PlaneA+3*RowBytes+4
        dc.l    Title
        dc.w    PlaneA+7*RowBytes+4
        dc.l    Columns
        dc.w    PlaneA+10*RowBytes+4
        dc.l    SetText
        dc.w    PlaneA+13*RowBytes+4
        dc.l    ClearText
        dc.w    PlaneA+20*RowBytes+4
        dc.l    OrderText
HeadersEnd:
Title:      dc.b "FM TIMER A STATUS",0
Columns:    dc.b "ADDR 4000   0  1  2  3",0
SetText:    dc.b "AFTER SET",0
ClearText:  dc.b "AFTER CLEAR",0
OrderText:  dc.b "READ ORDER  1 2 3 0",0
ErrorText:  dc.b "Z80 TEST ERROR",0
        even
        include "vdp-font.asm"
Z80Code:
        incbin "fm-status-z80.bin"
Z80CodeEnd:
        dcb.b   $1000-*,0
RomEnd:
        end
