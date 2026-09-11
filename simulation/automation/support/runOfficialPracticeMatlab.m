function [result, runDirectory] = runOfficialPracticeMatlab(question, robotId, outputRoot)
%RUNOFFICIALPRACTICEMATLAB 连接官方演练接口并保存脱敏明文日志。

validateattributes(question, {'numeric'}, {'scalar','integer'});
if ~ismember(question, [3,4])
    error("runOfficialPracticeMatlab:InvalidQuestion", ...
        "只支持问题3或问题4官方演练。");
end

robotId = string(robotId);
if strlength(robotId) == 0
    robotId = string(getenv("JAMMERS_ROBOT_ID"));
end
if strlength(robotId) == 0
    robotId = string(input("请输入模拟器当前登录队号：", "s"));
end
if strlength(robotId) == 0
    error("runOfficialPracticeMatlab:MissingRobotId", "队号不能为空。");
end

sourceDirectory = fileparts(mfilename("fullpath"));
if strlength(string(outputRoot)) == 0
    projectRoot = fileparts(fileparts(fileparts(fileparts(sourceDirectory))));
    outputRoot = fullfile(projectRoot, "results", "generated", ...
        "plaintext_logs");
end
stamp = string(datetime("now", "Format", "yyyyMMdd_HHmmss_SSS"));
runDirectory = fullfile(string(outputRoot), "q"+question+"-"+stamp);
if ~isfolder(runDirectory), mkdir(runDirectory); end

diary(fullfile(runDirectory, "run.log"));
diaryCleanup = onCleanup(@() diary("off"));
startedAt = string(datetime("now", "Format", "yyyy-MM-dd HH:mm:ss.SSS"));
timer = tic;
client = officialJammersClient(robotId);
result = [];
exitResponse = struct();
runError = [];

fprintf("Q%d official practice started; endpoint=http://127.0.0.1:2026\n", ...
    question);
try
    client.enter();
    if question == 3
        result = problem3AllDirection("", "", 20260911, nan, client);
    else
        result = problem4MixedDirection("", "", 20260911, nan, [], client);
    end
    exitResponse = client.exit();
catch exception
    runError = exception;
    if client.Entered && ~client.Closed
        try
            exitResponse = client.exit();
        catch exitException
            exitResponse = struct(exit_error=string(exitException.message));
        end
    end
end

wallRuntime = toc(timer);
writeEvents(fullfile(runDirectory, "events.jsonl"), ...
    client.redactedHistory());
if ~isempty(result)
    writeJson(fullfile(runDirectory, "result.json"), result);
    save(fullfile(runDirectory, "result.mat"), "result");
end
summary = struct( ...
    Mode="official_practice", ...
    FormalTest=false, ...
    Question=question, ...
    Algorithm="problem"+question+algorithmSuffix(question), ...
    Endpoint="http://127.0.0.1:2026", ...
    RobotIdStored=false, ...
    ActionCount=numel(client.History), ...
    ClearedCount=client.Robot.ClearCount, ...
    LastVirtualTimeS=client.Robot.VirtualTime, ...
    RemainingRealDurationAtEnterS=client.RemainingRealDurationS, ...
    ClientClosed=client.Closed, ...
    ExitResponse=exitResponse, ...
    StartedAt=startedAt, ...
    FinishedAt=string(datetime("now", ...
        "Format", "yyyy-MM-dd HH:mm:ss.SSS")), ...
    WallRuntimeS=wallRuntime, ...
    Error=errorText(runError));
writeJson(fullfile(runDirectory, "summary.json"), summary);

if isempty(runError)
    fprintf("Q%d official practice completed: cleared=%d, virtualTime=%.6f s\n", ...
        question, client.Robot.ClearCount, client.Robot.VirtualTime);
    fprintf("Plaintext logs: %s\n", runDirectory);
else
    fprintf(2, "Q%d failed; plaintext logs: %s\n", question, runDirectory);
    rethrow(runError);
end
end


function suffix = algorithmSuffix(question)
if question == 3
    suffix = "AllDirection";
else
    suffix = "MixedDirection";
end
end


function value = errorText(exception)
if isempty(exception)
    value = "";
else
    value = string(exception.identifier)+": "+string(exception.message);
end
end


function writeEvents(fileName, events)
fileId = fopen(fileName, "w", "n", "UTF-8");
if fileId < 0
    error("runOfficialPracticeMatlab:LogOpenFailed", ...
        "无法创建日志文件：%s", fileName);
end
fileCleanup = onCleanup(@() fclose(fileId));
for k = 1:numel(events)
    fprintf(fileId, "%s\n", jsonencode(events(k)));
end
end


function writeJson(fileName, value)
fileId = fopen(fileName, "w", "n", "UTF-8");
if fileId < 0
    error("runOfficialPracticeMatlab:LogOpenFailed", ...
        "无法创建日志文件：%s", fileName);
end
fileCleanup = onCleanup(@() fclose(fileId));
fprintf(fileId, "%s\n", jsonencode(value, PrettyPrint=true));
end
