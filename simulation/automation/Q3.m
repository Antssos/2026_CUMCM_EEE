% Q3 单轮演练/离线入口。AHK 已先点击问题3演练按钮。
offlineSet = 0;                 % 0=2026本机演练，1=离线仿真
algorithmVersion = "q3_v19_global_anchor_projection";
projectRoot = fileparts(fileparts(fileparts(mfilename("fullpath"))));
addpath(fullfile(projectRoot,"src","matlab"));
addpath(fullfile(projectRoot,"simulation","automation","support"));
addpath(fullfile(projectRoot,"simulation","offline"));

seed = 20260911;
sourceCount = 12;
if offlineSet == 0
    robotId = resolveJammersRobotId("");
    [result,runDirectory] = runOfficialPracticeMatlab(3,robotId,"");
    mode = "online";
else
    result = problem3AllDirection("","",seed,sourceCount);
    runDirectory = "";
    mode = "offline";
end
appendCsv(result,mode,runDirectory,projectRoot,3,algorithmVersion);

function file = appendCsv(result,mode,runDirectory,projectRoot,question,algorithmVersion)
folder = fullfile(projectRoot,"simulation","automation","csv");
if ~isfolder(folder), mkdir(folder); end
file = fullfile(folder,"problem"+question+".csv");
robot = result.Robot;
if result.CompletionCertified && result.ClearedCount >= 10
    averageTime = robot.VirtualTime/result.ClearedCount;
else
    averageTime = nan;
end
recentAverage = averageTime;
if isfile(file)
    old = readtable(file,TextType="string");
    if height(old)>0 && ismember("avg_time_per_source_s",string(old.Properties.VariableNames))
        values = old.avg_time_per_source_s(max(1,height(old)-28):height(old));
        recentAverage = mean([values;averageTime],"omitnan");
    end
end
row = table(string(datetime("now",Format="yyyy-MM-dd HH:mm:ss.SSS")),string(algorithmVersion),averageTime,recentAverage,string(mode), ...
    result.Seed,result.SourceCount,result.ClearedCount,result.ClearRate,result.CompletionCertified,result.UnresolvedCount, ...
    result.SafeContainmentPassed,robot.VirtualTime,robot.Distance,robot.MeasureCount,robot.ClearCount,robot.FailedClearCount, ...
    string(runDirectory),VariableNames=["run_time","algorithm_version","avg_time_per_source_s","recent30_avg_time_per_source_s","mode", ...
    "seed","source_count","cleared_count","clear_rate","completion_certified","unresolved_count", ...
    "safe_containment_passed","virtual_time_s","distance_m","measure_count","clear_count","failed_clear_count","run_directory"]);
if isfile(file), writetable(row,file,WriteMode="append",WriteVariableNames=false); else, writetable(row,file); end
end
