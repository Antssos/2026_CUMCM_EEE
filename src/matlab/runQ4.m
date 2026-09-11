function [result,runDirectory]=runQ4(offlineSet,robotId,outputRoot,seed,sourceCount)
%RUNQ4 Q4统一入口：0接本机2026模拟器，1运行独立离线环境。
defaultOfflineSet=0; % 只需修改这一行：0=线上演练，1=离线仿真

if nargin<1||isempty(offlineSet), offlineSet=defaultOfflineSet; end
legacyCall=ischar(offlineSet)||isstring(offlineSet);
if legacyCall % 兼容旧调用 runQ4(robotId,outputRoot)
    oldRobotId=string(offlineSet); oldOutput="";
    if nargin>=2, oldOutput=string(robotId); end
    offlineSet=0; robotId=oldRobotId; outputRoot=oldOutput;
else
    if nargin<2||isempty(robotId), robotId=""; end
    if nargin<3||isempty(outputRoot), outputRoot=""; end
end
if nargin<4||isempty(seed), seed=20260911; end
if nargin<5||isempty(sourceCount), sourceCount=12; end
if ~isscalar(offlineSet)||~ismember(offlineSet,[0,1])
    error("runQ4:InvalidOfflineSet","offlineSet 只能取 0 或 1。");
end

if offlineSet==0
    robotId=resolveJammersRobotId(robotId);
    [result,runDirectory]=runOfficialPracticeMatlab(4,robotId,outputRoot);
    appendSimulationCsv(4,result,"online",runDirectory);
else
    result=problem4MixedDirection("","",seed,sourceCount);
    runDirectory="";
    appendSimulationCsv(4,result,"offline",runDirectory);
end
end
