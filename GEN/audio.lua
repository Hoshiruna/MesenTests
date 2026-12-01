function audioResult(offset)
    return emu.read(0x1f00 + offset, emu.memType.genesisZ80Ram)
end

function checkAudio()
    if audioResult(0x10) ~= 0x41 or audioResult(0x11) ~= 0x55
        or audioResult(0x12) ~= 0x44 or audioResult(0x13) ~= 0x49 then
        return
    end
    if (audioResult(1) & 0x80) == 0 or (audioResult(2) & 0x80) ~= 0
        or (audioResult(3) & 1) ~= 0 or (audioResult(4) & 1) == 0
        or (audioResult(5) & 1) ~= 0 then
        error(string.format("YM2612 status %02X %02X %02X %02X %02X",
            audioResult(1), audioResult(2), audioResult(3), audioResult(4), audioResult(5)))
    end
    if audioResult(6) ~= 0x5a then
        error(string.format("Z80 ROM bank returned %02X, expected 5A", audioResult(6)))
    end
    -- Each instruction loop has the same base cost. Allow 2% for timer phase.
    local ram = audioResult(8) + 256 * audioResult(9)
    local rom = audioResult(10) + 256 * audioResult(11)
    if rom == 0 or rom * 100 >= ram * 98 then
        error(string.format("YM2612 status passed. Z80 reads per timer period: RAM=%d ROM=%d", ram, rom))
    end
    emu.exit(0)
end

emu.addEventCallback(checkAudio, emu.eventType.startFrame)
