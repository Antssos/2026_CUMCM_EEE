function [bounds, details] = localizationGeometryBounds(varargin)
%LOCALIZATIONGEOMETRYBOUNDS 兼容入口；第二问只返回最坏MEC半径证书。
% 新代码使用LOCALIZATIONMECBOUNDS；本函数只保留旧调用兼容性。
[bounds, details] = localizationMecBounds(varargin{:});
end
