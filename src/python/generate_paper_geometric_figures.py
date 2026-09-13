"""Generate geometric and physical mechanism figures for Questions 1-4."""

from pathlib import Path

import matplotlib as mpl
mpl.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from matplotlib.patches import Arc, Circle, Polygon, Wedge


ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "figures" / "generated" / "论文044几何物理配图"
BLUE, TEAL, GRAY, ORANGE = "#3F7897", "#4F9388", "#979EA3", "#C49155"
LIGHT, RED = "#D9E0E4", "#B7665B"


def style():
    mpl.rcParams.update({
        "font.family": "sans-serif",
        "font.sans-serif": ["Microsoft YaHei", "SimHei", "DejaVu Sans"],
        "axes.unicode_minus": False, "axes.spines.top": False,
        "axes.spines.right": False, "axes.edgecolor": "#333333",
        "axes.labelsize": 10, "xtick.labelsize": 9, "ytick.labelsize": 9,
        "grid.color": LIGHT, "grid.linewidth": .7, "savefig.dpi": 300,
    })


def save(fig, stem):
    OUT.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT / f"{stem}.png", bbox_inches="tight", facecolor="white")
    fig.savefig(OUT / f"{stem}.pdf", bbox_inches="tight", facecolor="white")
    plt.close(fig)


def clean(ax, lim=(-1, 1, -1, 1), equal=True):
    ax.set_xlim(lim[0], lim[1]); ax.set_ylim(lim[2], lim[3])
    if equal: ax.set_aspect("equal")
    ax.set_xticks([]); ax.set_yticks([])
    ax.spines[:].set_visible(False)


def q1_error_growth():
    fig, ax = plt.subplots(figsize=(8.2, 4.0))
    eps = 7
    ax.add_patch(Wedge((0, 0), 10, -eps, eps, facecolor=TEAL, alpha=.20,
                       edgecolor=TEAL, lw=1.4))
    ax.plot([0, 10], [0, 0], ls="--", color=GRAY, lw=1)
    for r in (3.2, 7.8):
        y = r * np.tan(np.deg2rad(eps))
        ax.plot([r, r], [-y, y], color=ORANGE, lw=2.2)
        ax.annotate("", (r, y), (r, -y), arrowprops=dict(arrowstyle="<->", color=ORANGE))
        ax.text(r + .15, y + .13, rf"$2r\tan\varepsilon$", color=ORANGE, fontsize=10)
        ax.scatter([r], [0], color=BLUE, s=28, zorder=4)
    ax.scatter([0], [0], color="black", s=45, zorder=5)
    ax.text(-.12, -.55, "$S_i$", fontsize=12)
    ax.text(8.5, .45, r"示向误差带 $\alpha_i\pm\varepsilon$", color=TEAL, fontsize=10)
    ax.text(5.4, -1.55, "相同角误差在远距离处形成更大的横向位置不确定性",
            ha="center", color="#555555", fontsize=10)
    clean(ax, (-.5, 10.5, -2.0, 2.0))
    save(fig, "图01_问题一角度误差的空间放大")


def q1_diameter_polygon():
    fig, ax = plt.subplots(figsize=(6.3, 5.0))
    pts = np.array([[-2.4,-.8],[-1.5,-2.0],[.7,-1.8],[2.4,-.4],[1.8,1.5],[-.5,2.0],[-2.1,1.0]])
    ax.add_patch(Polygon(pts, closed=True, facecolor=TEAL, alpha=.22, edgecolor=TEAL, lw=1.8))
    ax.scatter(pts[:,0], pts[:,1], s=26, color=TEAL, zorder=4)
    a, b = pts[0], pts[3]
    ax.plot([a[0], b[0]], [a[1], b[1]], color=ORANGE, lw=2.6)
    ax.scatter([a[0],b[0]],[a[1],b[1]], s=55, color=ORANGE, zorder=5)
    mid=(a+b)/2; rad=np.linalg.norm(a-b)/2
    ax.add_patch(Circle(mid,rad,fill=False,ls="--",lw=1.4,ec=GRAY))
    ax.text(a[0]-.3,a[1]-.25,"$A$",fontsize=11); ax.text(b[0]+.15,b[1]-.15,"$B$",fontsize=11)
    ax.text(mid[0],mid[1]+.2,r"$D(F)=\|A-B\|_2$",ha="center",color=ORANGE,fontsize=11)
    ax.annotate("只需枚举凸多边形顶点对",xy=pts[5],xytext=(-.3,2.75),ha="center",
                arrowprops=dict(arrowstyle="->",color="#555555"),fontsize=10)
    clean(ax,(-3.1,3.2,-2.7,3.1))
    save(fig,"图02_问题一凸定位域的直径端点")


def q2_tradeoff():
    fig, axes = plt.subplots(1,3,figsize=(11.0,3.4))
    titles=["(a) 交会角过小","(b) 角度与距离平衡","(c) 第二点距离过远"]
    configs=[((-2,-.25),(2,.25)),((-2,-1.3),(2,1.3)),((-4,-2.7),(4,2.7))]
    for ax,title,(s1,s2) in zip(axes,titles,configs):
        g=np.array([0.,0.]); s1=np.array(s1); s2=np.array(s2)
        for s,c in ((s1,BLUE),(s2,ORANGE)):
            v=g-s; ang=np.degrees(np.arctan2(v[1],v[0])); L=np.linalg.norm(v)*1.25
            ax.add_patch(Wedge(s,L,ang-4,ang+4,facecolor=c,alpha=.18,edgecolor=c,lw=1.1))
            ax.plot([s[0],g[0]],[s[1],g[1]],ls="--",lw=1,color=c)
        ax.scatter([*s1[:1],*s2[:1]],[s1[1],s2[1]],c=[BLUE,ORANGE],s=34)
        ax.scatter([0],[0],c=TEAL,s=42,zorder=5); ax.text(.12,.12,"$G$",fontsize=10)
        ax.set_title(title,fontsize=11); clean(ax,(-4.8,4.8,-3.4,3.4))
    fig.text(.5,.02,"定位精度同时受交会角与观测距离控制",ha="center",fontsize=10,color="#555555")
    fig.tight_layout(rect=(0,.06,1,1)); save(fig,"图03_问题二交会角与观测距离的几何权衡")


def q3_positive_negative():
    fig,ax=plt.subplots(figsize=(7.0,4.8))
    p=np.array([-2.,0.]); s=np.array([2.,0.])
    ax.axvspan(-4,0,color=TEAL,alpha=.18); ax.axvspan(0,4,color=GRAY,alpha=.10)
    ax.axvline(0,color=ORANGE,ls="--",lw=1.8)
    ax.scatter([p[0],s[0]],[0,0],c=[TEAL,GRAY],s=65,zorder=5)
    ax.text(-2.25,-.45,"正观测点 $p$",color=TEAL,fontsize=11); ax.text(1.55,-.45,"无信号点 $s$",color="#666",fontsize=11)
    gs=[(-1.2,1.15),(-.8,-1.05)]
    ax.scatter([x for x,y in gs],[y for x,y in gs],c=BLUE,s=45,zorder=5)
    for i,(x,y) in enumerate(gs,1):
        ax.plot([p[0],x],[0,y],color=TEAL,lw=1); ax.plot([s[0],x],[0,y],color=GRAY,lw=1)
        ax.text(x+.1,y+.1,rf"$G_{i}$",fontsize=10)
    ax.text(-2,1.85,r"保留：$\|G-p\|<\|G-s\|$",ha="center",fontsize=11,color=TEAL)
    ax.text(.12,1.85,"垂直平分线",color=ORANGE,fontsize=10)
    ax.text(2,1.55,"排除",ha="center",color="#777",fontsize=11)
    clean(ax,(-4,4,-2.2,2.3)); save(fig,"图04_问题三正负观测形成的半平面约束")


def q3_probe_contraction():
    fig,axes=plt.subplots(1,2,figsize=(8.8,4.0))
    for ax,title,r in zip(axes,["(a) 补测前","(b) 有效补测后"],[2.2,1.25]):
        center=np.array([0.,0.]); q=np.array([-3.,-1.2])
        ax.add_patch(Circle(center,r,fc=TEAL,ec=TEAL,alpha=.20,lw=1.6))
        ax.scatter([0],[0],c=BLUE,s=38); ax.text(.12,.1,"$O_c$",fontsize=10)
        ax.scatter([q[0]],[q[1]],c=ORANGE,s=45); ax.text(q[0]-.1,q[1]-.45,"补测点 $q$",ha="center",fontsize=10)
        ax.plot([q[0],0],[q[1],0],ls="--",color=ORANGE,lw=1.1)
        if r<2:
            ang=np.degrees(np.arctan2(-q[1],-q[0])); ax.add_patch(Wedge(q,4.2,ang-8,ang+8,fc=BLUE,ec=BLUE,alpha=.14))
        ax.set_title(title,fontsize=11); clean(ax,(-4.2,3.0,-3,3))
    fig.text(.5,.02,r"选取满足接收保证的补测点，使 $r_c'\leq\eta r_c$",ha="center",fontsize=10)
    fig.tight_layout(rect=(0,.06,1,1)); save(fig,"图05_问题三保证接收的补测与可行域收缩")


def q4_emission_physics():
    fig,axes=plt.subplots(1,2,figsize=(8.8,4.1))
    for ax,title,directional in zip(axes,["(a) 全向源","(b) 定向源"],[False,True]):
        if directional:
            ax.add_patch(Wedge((0,0),2.7,-90,90,fc=TEAL,ec=TEAL,alpha=.22,lw=1.6))
            ax.arrow(0,0,1.5,0,width=.025,head_width=.18,head_length=.22,color=ORANGE,length_includes_head=True)
            ax.text(1.0,.22,r"最大场强方向 $\psi$",fontsize=9,color=ORANGE)
        else: ax.add_patch(Circle((0,0),2.7,fc=TEAL,ec=TEAL,alpha=.18,lw=1.6))
        ax.scatter([0],[0],c=RED,s=55,zorder=5); ax.text(-.15,-.42,"源 $G$",fontsize=10)
        pts=np.array([[1.8,1.0],[-1.8,1.0],[1.7,-1.2]])
        ax.scatter(pts[:,0],pts[:,1],c=[BLUE,GRAY,BLUE],s=42)
        if directional:
            ax.text(-2.0,1.35,"背面：即使距离足够\n仍无信号",ha="center",fontsize=9,color="#666")
        ax.set_title(title,fontsize=11); clean(ax,(-3.2,3.2,-3.0,3.0))
    fig.tight_layout(); save(fig,"图06_问题四全向源与定向源的物理接收区域")


def q4_no_signal_causes():
    fig,axes=plt.subplots(1,2,figsize=(9.2,4.0))
    for ax,title,cause in zip(axes,["(a) 距离过远","(b) 位于发射背面"],[0,1]):
        ax.add_patch(Wedge((0,0),2.6,-90,90,fc=TEAL,ec=TEAL,alpha=.20,lw=1.5))
        ax.scatter([0],[0],c=RED,s=52); ax.arrow(0,0,1.25,0,width=.02,head_width=.16,head_length=.2,color=ORANGE)
        s=np.array([3.4,.9]) if cause==0 else np.array([-1.5,1.1])
        ax.scatter([s[0]],[s[1]],marker="x",c=GRAY,s=85,lw=2)
        ax.plot([0,s[0]],[0,s[1]],ls="--",color=GRAY,lw=1)
        ax.text(s[0],s[1]+.3,"无信号点 $s$",ha="center",fontsize=10)
        ax.set_title(title,fontsize=11); clean(ax,(-3.3,4.2,-2.8,2.8))
    fig.text(.5,.02,r"一次无信号对应 $D_s\cup H_s^{-}(\psi)$，不能直接排除候选源位置",ha="center",fontsize=10)
    fig.tight_layout(rect=(0,.06,1,1)); save(fig,"图07_问题四无信号观测的两种物理原因")


def q4_side_probes():
    fig,ax=plt.subplots(figsize=(7.4,4.7))
    poly=np.array([[0,0], [4.8,.75],[5.1,1.35],[1.0,.45]])
    ax.add_patch(Polygon(poly,closed=True,fc=TEAL,ec=TEAL,alpha=.22,lw=1.6))
    ax.plot([0,5.5],[0,1.05],ls="--",color=GRAY,lw=1)
    xi=3.0; lower=.49; upper=1.03
    ax.plot([xi,xi],[lower,upper],color=ORANGE,lw=2)
    ax.scatter([xi,xi],[lower,upper],c=ORANGE,s=58,zorder=6)
    ax.text(xi-.42,lower-.4,"$q_-$",fontsize=11); ax.text(xi+.12,upper+.15,"$q_+$",fontsize=11)
    ax.annotate(r"截面 $\xi^*=a+\lambda(b-a)$",xy=(xi,(lower+upper)/2),xytext=(3.8,-.25),
                arrowprops=dict(arrowstyle="->",color="#555"),fontsize=10)
    ax.text(1.6,1.25,"当前示向可行域",color=TEAL,fontsize=10)
    ax.text(4.35,1.75,"两侧探针分别检验\n发射正面与背面",ha="center",fontsize=10)
    clean(ax,(-.4,5.8,-.7,2.3)); save(fig,"图08_问题四示向扇形两侧探针构造")


def main():
    style(); q1_error_growth(); q1_diameter_polygon(); q2_tradeoff()
    q3_positive_negative(); q3_probe_contraction(); q4_emission_physics()
    q4_no_signal_causes(); q4_side_probes(); print(OUT)


if __name__ == "__main__": main()
