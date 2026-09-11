function [result, runDirectory] = runQ3(robotId, outputRoot)
%RUNQ3 运行问题3官方演练并导出脱敏的非加密日志。
%   RUNQ3() 从环境变量 JAMMERS_ROBOT_ID 读取队号；若未设置，则在
%   MATLAB 命令行临时询问。此入口只连接 127.0.0.1:2026，不提供正式
%   测试模式。

if nargin < 1, robotId = ""; end
if nargin < 2, outputRoot = ""; end
[result, runDirectory] = runOfficialPracticeMatlab(3, robotId, outputRoot);
end
