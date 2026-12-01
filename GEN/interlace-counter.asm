; SPDX-License-Identifier: GPL-3.0-or-later
; Assemble with ASM68K /p "interlace-counter.asm,interlace-counter.gen"

Results         equ     $ff0000
PlaneA          equ     $c000
RowBytes        equ     64*2
LabelCol        equ     2
ReadCol         equ     19
TargetCol       equ     25
Green           equ     $2000
Red             equ     $4000

        org     0
        dc.l    $ffff00,Start
        dcb.l   62,Halt
        dc.b    "SEGA MEGA DRIVE "
        dcb.b   $120-*,32
        dc.b    "INTERLACE V COUNTER"
        dcb.b   $150-*,32
        dc.b    "INTERLACE V COUNTER"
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
        beq.s   InitVdp
        move.l  #'SEGA',$a14000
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
        move.l  #$c0220000,(a5)
        move.w  #$00c4,(a4)
        move.l  #$c0420000,(a5)
        move.w  #$048e,(a4)
        move.w  #$8144,(a5)

        lea     Results,a3
        moveq   #$3f,d1
        bsr     WaitForV
        moveq   #$40,d1
        bsr     WaitForV
        bsr     SamplePorts
        move.w  #$8c06,(a5)    ; Request double-density interlace.
        bsr     SamplePorts

        bsr     WaitForVblank
        bsr     RecordSample   ; Use the status word that first showed VBlank.

; At the VBlank edge H is near $85. Sample again after the H counter wraps,
; safely after H=$01 but before V increments from the VBlank starting line.
        move.w  #$ffff,d7
WaitEarlyH:
        move.b  1(a6),d0
        cmpi.b  #$20,d0
        blo.s   TryEarlyH
        cmpi.b  #$60,d0
        blo.s   EarlyH
TryEarlyH:
        dbra    d7,WaitEarlyH
        bra     TimingError
EarlyH:
        bsr     SamplePorts

        move.w  #$ffff,d7
WaitActive:
        move.w  (a5),d0
        btst    #3,d0
        dbeq    d7,WaitActive
        bne     TimingError
        moveq   #0,d1
        bsr     WaitForV
        bsr     WaitForVChange
        bsr     SamplePorts

        moveq   #-$02,d1       ; Wait for the original FE -> 01 test point.
        bsr     WaitForV
        bsr     WaitForVChange
        bsr     SamplePorts
        move.w  #$8c00,(a5)
        bsr     SamplePorts

        bsr     WaitForVblank
        bsr     RecordSample
        bra     ShowResults

SamplePorts:
        move.w  (a5),d0
RecordSample:
        move.b  (a6),(a3)+
        lsr.w   #4,d0
        andi.b  #1,d0
        move.b  d0,(a3)+
        rts

WaitForV:
        move.w  #$ffff,d7
AwaitV:
        cmp.b   (a6),d1
        dbeq    d7,AwaitV
        bne     TimingError
        rts

WaitForVChange:
        move.w  #$ffff,d7
AwaitNewV:
        cmp.b   (a6),d1
        dbne    d7,AwaitNewV
        beq     TimingError
        rts

WaitForVblank:
        move.w  #$ffff,d7
AwaitBlank:
        move.w  (a5),d0
        btst    #3,d0
        dbne    d7,AwaitBlank
        beq     TimingError
        rts

ShowResults:
        bsr     LoadFont
        lea     Headers(pc),a2
        moveq   #(HeadersEnd-Headers)/6-1,d7
DrawHeaders:
        move.w  (a2)+,d0
        movea.l (a2)+,a0
        bsr     SetMapAddress
        bsr     DrawText
        dbra    d7,DrawHeaders

        lea     Results,a3
        lea     SampleRows(pc),a2
        move.w  #PlaneA+8*RowBytes,d6
        moveq   #(SampleRowsEnd-SampleRows)/6-1,d7
DrawRow:
        movea.l (a2)+,a0
        move.w  (a2)+,d5
        move.w  d6,d0
        addq.w  #2*LabelCol,d0
        bsr     SetMapAddress
        bsr     DrawText

        move.w  (a3)+,d4
        move.w  d6,d0
        addi.w  #2*ReadCol,d0
        bsr     SetMapAddress
        move.w  #Green,d2
        cmp.w   d5,d4
        beq.s   DrawRead
        move.w  #Red,d2
DrawRead:
        move.w  d4,d0
        bsr.s   DrawSample

        move.w  d6,d0
        addi.w  #2*TargetCol,d0
        bsr     SetMapAddress
        moveq   #0,d2
        move.w  d5,d0
        bsr.s   DrawSample
        addi.w  #2*RowBytes,d6
        dbra    d7,DrawRow
Display:
        move.w  #$8144,(a5)
Halt:
        bra.s   Halt

; Each result contains V in the upper byte and ODD in the lower byte.
DrawSample:
        move.w  d0,d3
        lsr.w   #8,d0
        move.w  d0,d1
        lsr.b   #4,d0
        bsr.s   DrawNibble
        move.w  d1,d0
        bsr.s   DrawNibble
        move.w  d2,(a4)
        move.w  d3,d0
DrawNibble:
        andi.w  #$f,d0
        lea     HexDigits(pc),a1
        move.b  (a1,d0.w),d0
        subi.w  #' ',d0
        or.w    d2,d0
        move.w  d0,(a4)
        rts

TimingError:
        move.w  #$8c00,(a5)
        bsr     LoadFont
        move.w  #PlaneA+12*RowBytes+2*LabelCol,d0
        bsr     SetMapAddress
        lea     TimingMessage(pc),a0
        bsr     DrawText
        bra.s   Display

        include "vdp-text.asm"

Registers:
        dc.w    $8004,$8104,$8230,$833c,$8407,$857c,$8600,$8700
        dc.w    $8800,$8900,$8aff,$8b00,$8c00,$8d3e,$8e00,$8f02
        dc.w    $9001,$9100,$9200
RegistersEnd:

Headers:
        dc.w    PlaneA+3*RowBytes+2*LabelCol
        dc.l    Title
        dc.w    PlaneA+6*RowBytes+2*ReadCol
        dc.l    ReadHeader
        dc.w    PlaneA+6*RowBytes+2*TargetCol
        dc.l    TargetHeader
        dc.w    PlaneA+25*RowBytes+2*LabelCol
        dc.l    Legend
HeadersEnd:

SampleRows:
        dc.l    BeforeWrite
        dc.w    $4000
        dc.l    AfterWrite
        dc.w    $4000
        dc.l    AtVblank
        dc.w    $c100
        dc.l    LaterVblank
        dc.w    $c101
        dc.l    Active
        dc.w    $0201
        dc.l    CounterWrap
        dc.w    $0101
        dc.l    DisableWrite
        dc.w    $0101
        dc.l    DisableVblank
        dc.w    $e000
SampleRowsEnd:

Title:          dc.b    "INTERLACE TIMING",0
ReadHeader:     dc.b    "READ",0
TargetHeader:   dc.b    "TARGET",0
BeforeWrite:    dc.b    "BEFORE WRITE",0
AfterWrite:     dc.b    "AFTER WRITE",0
AtVblank:       dc.b    "VBLANK EDGE",0
LaterVblank:    dc.b    "LATER IN VBLANK",0
Active:         dc.b    "ACTIVE LINE 1",0
CounterWrap:    dc.b    "FE TO 01",0
DisableWrite:   dc.b    "AFTER DISABLE",0
DisableVblank:  dc.b    "DISABLE VBLANK",0
Legend:         dc.b    "V IN BASE 16   ODD BIT",0
TimingMessage:  dc.b    "SCANLINE TIMING ERROR",0
HexDigits:      dc.b    "0123456789ABCDEF"
        even
        include "vdp-font.asm"
RomEnd:
        end
