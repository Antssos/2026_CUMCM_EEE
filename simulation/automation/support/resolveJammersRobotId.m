function robotId=resolveJammersRobotId(robotId)
%RESOLVEJAMMERSROBOTID Read explicit, environment, or ignored local identity.
if nargin<1, robotId=""; end
robotId=string(robotId);
if strlength(robotId)==0, robotId=string(getenv("JAMMERS_ROBOT_ID")); end

root=fileparts(fileparts(fileparts(fileparts(mfilename("fullpath")))));
file=fullfile(root,"local","simulator_robot_id.txt");
if strlength(robotId)==0&&isfile(file), robotId=strtrim(string(fileread(file))); end
if strlength(robotId)==0
    robotId=string(input("首次运行请输入模拟器队号：","s"));
    if strlength(robotId)>0
        folder=fileparts(file); if ~isfolder(folder), mkdir(folder); end
        id=fopen(file,"w","n","UTF-8"); cleaner=onCleanup(@()fclose(id));
        fprintf(id,"%s\n",robotId);
    end
end
if isempty(regexp(robotId,"^[A-Za-z0-9_-]+$","once"))
    error("resolveJammersRobotId:InvalidRobotId","模拟器队号格式无效。");
end
end
