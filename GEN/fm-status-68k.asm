; SPDX-License-Identifier: GPL-3.0-or-later
; ASM68K /p "fm-status-68k.asm,fm-status-68k.gen"
Fm              equ     $a04000
Z80Bus          equ     $a11100
Z80Reset        equ     $a11200
PlaneA          equ     $c000
RowBytes        equ     128
Results         equ     $ff0000
SetBits         equ     Results
ClearBits       equ     SetBits+4
Word02          equ     ClearBits+4
Word00          equ     Word02+2
LatchBits       equ     Word00+2

        org     0
        dc.l    $ffff00,Start
        dcb.l   62,Halt
        dc.b    "SEGA MEGA DRIVE "
        dcb.b   $120-*,32
        dc.b    "68000 FM STATUS"
        dcb.b   $150-*,32
        dc.b    "68000 FM STATUS"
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
        move.w  #$0100,Z80Bus
        move.w  #$0100,Z80Reset
        move.w  #$ffff,d0
WaitForGrant:
        btst    #0,Z80Bus
        dbeq    d0,WaitForGrant
        bne     Error

        lea     Fm,a3
        bsr     ClearTimer
        moveq   #$24,d1
        moveq   #-1,d2          ; Timer A load value: $3ff.
        bsr.s   WriteReg
        moveq   #$25,d1
        moveq   #3,d2
        bsr.s   WriteReg
        move.b  (a3),d0         ; Seed the latch with Timer A clear.

        bsr.s   StartTimer
        lea     SetBits,a1
        bsr.s   SampleBytes
        bsr.s   ClearTimer
        bsr.s   SampleBytes     ; Advances from ClearBits to Word02.

        bsr.s   StartTimer
        move.w  2(a3),Word02    ; Read port 2 while the last sample is clear.
        move.w  (a3),Word00     ; Read port 0 and capture both 68000 byte lanes.
        move.b  (a3),d0         ; Seed the expiry test with a port 0 byte read.

        lea     LatchBits,a1
        moveq   #0,d1
        bsr.s   WaitForLine     ; Align the frame waits to V=0.
        bsr.s   WaitEightFrames
        move.b  3(a3),(a1)+
        bsr.s   WaitEightFrames
        move.b  3(a3),(a1)+
        move.b  (a3),(a1)+      ; Timer A is still running. Refresh the latch.
        move.b  3(a3),(a1)
        bsr.s   ClearTimer
        bra     ShowResults

StartTimer:
        moveq   #$27,d1
        moveq   #$05,d2         ; Start Timer A and enable its flag.
        bra.s   WriteReg
ClearTimer:
        moveq   #$27,d1
        moveq   #$30,d2         ; Stop both timers and clear their flags.
WriteReg:
        move.b  d1,(a3)
        bsr.s   WriteDelay
        move.b  d2,1(a3)
WriteDelay:
        moveq   #63,d0
WaitWrite:
        dbra    d0,WaitWrite
        rts

; Store bytes in address order. Read port 0 after the alternate ports.
SampleBytes:
        move.b  1(a3),1(a1)
        move.b  2(a3),2(a1)
        move.b  3(a3),3(a1)
        move.b  (a3),(a1)
        addq.l  #4,a1
        rts

WaitEightFrames:
        moveq   #7,d2
WaitFrame:
        move.w  #$80,d1
        bsr.s   WaitForLine
        moveq   #0,d1
        bsr.s   WaitForLine
        dbra    d2,WaitFrame
        rts

WaitForLine:
        move.w  #$ffff,d0
WaitLine:
        cmp.b   (a6),d1
        dbeq    d0,WaitLine
        bne     Error
        rts

ShowResults:
        lea     Headers(pc),a2
        moveq   #(HeadersEnd-Headers)/6-1,d7
DrawHeaders:
        move.w  (a2)+,d0
        movea.l (a2)+,a0
        bsr     SetMapAddress
        bsr     DrawText
        dbra    d7,DrawHeaders

        lea     SetBits,a1
        move.w  #PlaneA+6*RowBytes+2*16,d6
        moveq   #6,d5
        bsr.s   DrawBits
        move.w  #PlaneA+8*RowBytes+2*16,d6
        bsr.s   DrawBits

        move.w  #PlaneA+14*RowBytes+2*16,d0
        move.w  Word02,d2
        bsr.s   DrawWord
        move.w  #PlaneA+14*RowBytes+2*23,d0
        move.w  Word00,d2
        bsr.s   DrawWord

        lea     LatchBits,a1
        move.w  #PlaneA+20*RowBytes+2*16,d6
        moveq   #8,d5
        bsr.s   DrawBits
Display:
        move.w  #$8144,(a5)
Halt:
        bra.s   Halt

DrawBits:
        moveq   #3,d7
DrawBit:
        move.w  d6,d0
        bsr     SetMapAddress
        moveq   #1,d0
        and.b   (a1)+,d0
        addi.w  #'0'-' ',d0
        move.w  d0,(a4)
        add.w   d5,d6
        dbra    d7,DrawBit
        rts

DrawWord:
        bsr     SetMapAddress
        lea     HexDigits(pc),a0
        moveq   #3,d1
DrawNibble:
        rol.w   #4,d2
        moveq   #$0f,d0
        and.w   d2,d0
        move.b  (a0,d0.w),d0
        subi.w  #' ',d0
        move.w  d0,(a4)
        dbra    d1,DrawNibble
        rts

Error:
        move.w  #PlaneA+6*RowBytes+4,d0
        bsr     SetMapAddress
        lea     ErrorText(pc),a0
        bsr     DrawText
        bra.s   Display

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
        dc.w    PlaneA+2*RowBytes+4
        dc.l    Title
        dc.w    PlaneA+4*RowBytes+4
        dc.l    ByteColumns
        dc.w    PlaneA+6*RowBytes+4
        dc.l    SetText
        dc.w    PlaneA+8*RowBytes+4
        dc.l    ClearText
        dc.w    PlaneA+10*RowBytes+4
        dc.l    ByteOrder
        dc.w    PlaneA+12*RowBytes+4
        dc.l    WordColumns
        dc.w    PlaneA+14*RowBytes+4
        dc.l    WordText
        dc.w    PlaneA+18*RowBytes+4
        dc.l    LatchColumns
        dc.w    PlaneA+20*RowBytes+4
        dc.l    LatchText
        dc.w    PlaneA+23*RowBytes+4
        dc.l    LatchWait
        dc.w    PlaneA+24*RowBytes+4
        dc.l    LatchOrder
HeadersEnd:
Title:        dc.b "68000 FM STATUS",0
ByteColumns:  dc.b "ADDR A04000   0  1  2  3",0
SetText:      dc.b "AFTER SET",0
ClearText:    dc.b "AFTER CLEAR",0
ByteOrder:    dc.b "READ ORDER  1 2 3 0",0
WordColumns:  dc.b "WORD READS    02     00",0
WordText:     dc.b "WHEN SET",0
LatchColumns: dc.b "LATCH TIME    8F  16F 00  03",0
LatchText:    dc.b "TIMER A",0
LatchWait:    dc.b "READ 03 AT 8 AND 16 FRAMES",0
LatchOrder:   dc.b "THEN READ 00 AND 03",0
ErrorText:    dc.b "BUS OR SCANLINE ERROR",0
HexDigits:    dc.b "0123456789ABCDEF"
        even
        include "vdp-font.asm"
        dcb.b   $1000-*,0
RomEnd:
        end
