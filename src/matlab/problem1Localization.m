function result = problem1Localization(pts, ang, err)
%PROBLEM1LOCALIZATION 计算示向度交会定位区域及其直径。
if nargin < 3
    err = 1;
end
validateattributes(pts,{'double'},{'2d','ncols',2,'finite'});
validateattributes(ang,{'double'},{'vector','numel',size(pts,1),'finite'});
validateattributes(err,{'double'},{'scalar','finite','positive','<',90});
ang=ang(:); [A,b]=bearingHalfplanes(pts,ang,err);
na=sort(mod(atan2(A(:,2),A(:,1)),2*pi));
if max(diff([na;na(1)+2*pi]))>=pi-1e-10
    error("problem1Localization:Unbounded", ...
        "观测几何不能形成有界定位区域，需要增加不同方位的检测点。");
end
tol=1e-7*max(1,max(abs(b))); c=zeros(0,2);
for i = 1:size(A, 1)-1
    for j = i+1:size(A, 1)
        M=A([i,j],:); if abs(det(M))<=1e-12, continue; end
        p=M\b([i,j]);
        if all(A*p<=b+tol), c(end+1,:)=p.'; end %#ok<AGROW>
    end
end
c=unique(c,"rows");
if isempty(c)
    error("problem1Localization:Empty", ...
        "示向约束没有公共交集，请检查观测值和误差界。");
end
if size(c,1)<3
    error("problem1Localization:Degenerate", ...
        "定位区域退化为点或线段，不能形成二维多边形。");
end
h=convhull(c(:,1),c(:,2)); v=c(h(1:end-1),:);
if polyarea(v(:,1),v(:,2))<=tol
    error("problem1Localization:Degenerate", ...
        "定位区域为空或退化，不能形成二维多边形。");
end
D=hypot(v(:,1)-v(:,1).',v(:,2)-v(:,2).'); [d,k]=max(D,[],"all");
[i,j]=ind2sub(size(D),k); pair=v([i,j],:); cc=mean(pair,1); cr=d/2;
ex=max(0,max(hypot(v(:,1)-cc(1),v(:,2)-cc(2)))-cr);
result.status = "bounded";
result.vertices=v; result.diameter=d; result.diameterPair=pair;
result.circleCenter=cc; result.circleRadius=cr;
result.diameterCircleCovers=ex<=tol; result.maximumCircleExcess=ex;
end
function [A,b]=bearingHalfplanes(p,a,e)
n=size(p,1);
A = zeros(2*n, 2);
b = zeros(2*n, 1);
for k = 1:n
    lo=deg2rad(a(k)-e); hi=deg2rad(a(k)+e);
    A(2*k-1,:)=[sin(lo),-cos(lo)]; A(2*k,:)=[-sin(hi),cos(hi)];
    b(2*k-1:2*k)=A(2*k-1:2*k,:)*p(k,:).';
end
end
