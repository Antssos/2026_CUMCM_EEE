function bounds = localizationMecBounds(secondPoints, errorDeg, angleStepDeg)
%LOCALIZATIONMECBOUNDS 连续第二次示向度下最坏MEC半径的内外包界。
%   BOUNDS(:,1:2) 分别为MEC半径下界和上界；每行对应一个第二
%   检测点。该函数保留原有公开接口，统一的直径与MEC评价由
%   LOCALIZATIONGEOMETRYBOUNDS 实现。

arguments
    secondPoints (:,2) double {mustBeFinite}
    errorDeg (1,1) double {mustBePositive,mustBeLessThan(errorDeg,90)} = 1
    angleStepDeg (1,1) double {mustBePositive,mustBeLessThanOrEqual(angleStepDeg,5)} = 0.05
end

% 保留历史调用者依赖的错误标识符。
[clearance, minimumSeparation, separationTolerance] = ...
    problem2FirstPriorClearance(secondPoints,errorDeg);
invalidRows = find(clearance <= minimumSeparation + separationTolerance);
if ~isempty(invalidRows)
    error("localizationMecBounds:SecondPointTooClose", ...
        "第二检测点第 %d 行到首次先验区域的最短距离为 %.9g m，" + ...
        "必须严格大于 %.9g m。", invalidRows(1), clearance(invalidRows(1)), ...
        minimumSeparation);
end

geometryBounds = localizationGeometryBounds( ...
    secondPoints,errorDeg,angleStepDeg);
bounds = geometryBounds(:,3:4);
end
