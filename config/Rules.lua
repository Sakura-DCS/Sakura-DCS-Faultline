-- Faultline: either coalition can seize the opposing core.
local BLUE, RED = coalition.side.BLUE, coalition.side.RED
local act = trigger.action
local radius, alertRadius, holdSeconds, step = 6000, 25000, 60, 5
local core = {[12]=RED, [31]=BLUE}
local sideName = {[RED]="红方", [BLUE]="蓝方"}
local function enemy(side) return side == RED and BLUE or RED end
local blueTypes = {"M1126 Stryker ICV","M 818","M-113","M-1 Abrams","Hummer","M1126 Stryker ICV","M 818"}
local redTypes = {"BMP-2","Ural-4320-31","BTR-80","T-72B","BRDM-2","BMP-2","Ural-4320-31"}
local aaTypes = {
    [BLUE]={"M1097 Avenger","Vulcan","Vulcan"},
    [RED]={"Strela-1 9P31","ZSU-23-4 Shilka","Ural-375 ZU-23"},
}
