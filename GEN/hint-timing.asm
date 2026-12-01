; SPDX-License-Identifier: GPL-3.0-or-later
; Assemble with ASM68K /p "hint-timing.asm,hint-timing.gen"

Results         equ     $ff0000
PlaneA          equ     $c000
RowBytes        equ     64*2
SampleCol       equ     8
SampleGap       equ     7
SamplesPerMode  equ     3
ColorTop        equ     $0200
ColorBand       equ     $0440
ColorToggle     equ     ColorTop^ColorBand
ModeH32         equ     $8c00
ModeH40         equ     $8c81
StatusVblank    equ     3
        org     0
        dc.l    $ffff00,Start
        dcb.l   26,Halt
        dc.l    HintHandler,Halt,VintHandler
        dcb.l   33,Halt
        dc.b    "SEGA MEGA DRIVE "
        dcb.b   $120-*,32
        dc.b    "HINT HANDLER TIMING"
        dcb.b   $150-*,32
        dc.b    "HINT HANDLER TIMING"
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
        move.w  #ColorTop,(a4)
        move.w  #$0eee,(a4)
        move.w  #$8144,(a5)

        lea     Results,a3
        move.w  #ColorBand,d4
        move.w  #ModeH32,d5
        bsr.s   MeasureMode
        move.w  #ModeH40,d5
        bsr.s   MeasureMode
        bra     ShowResults

MeasureMode:
        bsr.s   WaitActive
        bsr.s   WaitBlank
        move.w  d5,(a5)
        moveq   #0,d6
        move.w  #$8014,(a5)
        move.w  #$8164,(a5)
        move.w  #$2300,sr
        bsr.s   WaitActive    ; Acknowledge any pending IRQs before arming.

        move.w  #$2700,sr
        moveq   #SamplesPerMode,d6
AwaitSample:
        stop    #$2300
        move.w  #$2700,sr
        tst.b   d6
        bgt.s   AwaitSample
        bmi     TimingError
        rts

WaitActive:
        move.w  #$ffff,d7
ReadActive:
        move.w  (a5),d0
        btst    #StatusVblank,d0
        dbeq    d7,ReadActive
        bne     TimingError
        rts

WaitBlank:
        move.w  #$ffff,d7
ReadBlank:
        move.w  (a5),d0
        btst    #StatusVblank,d0
        dbne    d7,ReadBlank
        beq     TimingError
        rts

HintHandler:
        move.w  (a6),d1       ; First instruction for both H32 and H40.
        move.w  #$2600,sr     ; Keep a VINT out of the CRAM command.
        tst.b   d6
        ble.s   DrawBand
        move.w  d1,(a3)+
        subq.b  #1,d6
DrawBand:
        move.l  #$c0000000,(a5)
        move.w  d4,(a4)
        eori.w  #ColorToggle,d4
        rte

VintHandler:
        tst.b   d6
        ble.s   ResetBand
        moveq   #-1,d6       ; VBlank arrived before all three HINTs.
ResetBand:
        move.l  #$c0000000,(a5)
        move.w  #ColorTop,(a4)
        move.w  #ColorBand,d4
        rte

ShowResults:
        bsr     LoadFont
        move.w  #ModeH32,(a5)
        lea     TextRows(pc),a2
        moveq   #(TextRowsEnd-TextRows)/6-1,d7
DrawLabels:
        move.w  (a2)+,d0
        movea.l (a2)+,a0
        bsr     SetMapAddress
        bsr     DrawText
        dbra    d7,DrawLabels

        lea     Results,a3
        move.w  #PlaneA+10*RowBytes+2*SampleCol,d5
        bsr.s   DrawSamples
        move.w  #PlaneA+13*RowBytes+2*SampleCol,d5
        bsr.s   DrawSamples
        move.w  #$8164,(a5)
Listen:
        stop    #$2300
        bra.s   Listen

DrawSamples:
        moveq   #SamplesPerMode-1,d7
DrawSample:
        move.w  d5,d0
        bsr     SetMapAddress
        move.w  (a3)+,d3
        move.w  d3,d0
        lsr.w   #8,d0
        bsr.s   DrawByte
        move.w  #0,(a4)
        move.w  d3,d0
        bsr.s   DrawByte
        addi.w  #2*SampleGap,d5
        dbra    d7,DrawSample
        rts

DrawByte:
        move.w  d0,d2
        lsr.w   #4,d0
        bsr.s   DrawNibble
        move.w  d2,d0
DrawNibble:
        andi.w  #$f,d0
        lea     HexDigits(pc),a1
        move.b  (a1,d0.w),d0
        subi.w  #' ',d0
        move.w  d0,(a4)
        rts

TimingError:
        move.w  #$2700,sr
        move.w  #$8004,(a5)
        bsr     LoadFont
        move.w  #ModeH32,(a5)
        move.w  #PlaneA+12*RowBytes+4,d0
        bsr     SetMapAddress
        lea     ErrorText(pc),a0
        bsr     DrawText
        move.w  #$8144,(a5)
Halt:
        bra.s   Halt

        include "vdp-text.asm"

Registers:
        dc.w    $8004,$8104,$8230,$833c,$8407,$857c,$8600,$8700
        dc.w    $8800,$8900,$8a3f,$8b00,ModeH32,$8d3e,$8e00,$8f02
        dc.w    $9001,$9100,$9200
RegistersEnd:

TextRows:
        dc.w    PlaneA+3*RowBytes+4
        dc.l    Title
        dc.w    PlaneA+7*RowBytes+2*SampleCol
        dc.l    ColumnLabels
        dc.w    PlaneA+8*RowBytes+2*SampleCol
        dc.l    CounterLabels
        dc.w    PlaneA+10*RowBytes+4
        dc.l    NameH32
        dc.w    PlaneA+13*RowBytes+4
        dc.l    NameH40
        dc.w    PlaneA+19*RowBytes+4
        dc.l    ReadoutNote
        dc.w    PlaneA+21*RowBytes+4
        dc.l    BandNote
TextRowsEnd:

Title:          dc.b    "HINT HANDLER TIMING",0
ColumnLabels:   dc.b    "FIRST  SECOND THIRD",0
CounterLabels:  dc.b    "V  H   V  H   V  H",0
NameH32:        dc.b    "H32",0
NameH40:        dc.b    "H40",0
ReadoutNote:    dc.b    "V AND H IN BASE 16",0
BandNote:       dc.b    "H32 LIVE COLOR BANDS",0
ErrorText:      dc.b    "HINT TIMING ERROR",0
HexDigits:      dc.b    "0123456789ABCDEF"
        even
        include "vdp-font.asm"
RomEnd:
        end
