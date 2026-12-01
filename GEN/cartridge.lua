function saveWord(offset)
    return emu.read(offset, emu.memType.genesisM68KRam) * 256
        + emu.read(offset + 1, emu.memType.genesisM68KRam)
end

function checkSave()
    if saveWord(0) ~= 0x5341 or saveWord(2) ~= 0x5645 then return end
    local before, after, nack = saveWord(0x10), saveWord(0x12), saveWord(0x14)
    if nack == 0 then
        if (before == 0xffff and after == 0xa55a) or (before == 0xff and after == 0xa5) then
            emu.exit(10)
            return
        end
        if before == after and (before == 0xa55a or before == 0xa5) then
            emu.exit(11)
            return
        end
    end
    error(string.format("save cell before=%04X after=%04X NACK=%04X", before, after, nack))
end

emu.addEventCallback(checkSave, emu.eventType.startFrame)
