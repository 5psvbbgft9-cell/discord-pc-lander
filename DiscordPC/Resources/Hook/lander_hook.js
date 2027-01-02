(function(){
'use strict';
if(window.BienYexFinal||window.__yex_killed)return;
window.BienYexFinal=true;
var UA=navigator.userAgent||'';
var IS_IOS=true;
var IS_WEBKIT=true;
var IS_SAFARI=true;
var NEED_IOS_FIX=true;
window.__landerHookActive=true;
function yexLog(){if(window.YEX_DEBUG)console.log.apply(console,['[YEX]'].concat([].slice.call(arguments)));}
function yexWarn(){if(window.YEX_DEBUG)console.warn.apply(console,['[YEX]'].concat([].slice.call(arguments)));}
function yexErr(where,e){try{window.__yex_lastError=where+': '+((e&&e.message)||e);}catch(_){}yexWarn(where,e);}
var P={
gain:0,bitrate:510000,micMutedManual:false,useBlazin:false,useOverMode:false,useSweetChain:false,
micYetiClassic:false,outputRouting:'Stereo',micPreset:'Manual',
micPosX:0,micPosY:0,micPosZ:0,micAutoPan:false,micXMod:0,micXModSpeed:0.5,micYMod:0,micYModSpeed:0.5,
micInHeadPan:0,micAutoInHead:false,micAutoInHeadSpeed:5,micAutoDodge:false,micPanToOpponent:false,
micPitch:0,pitchMode:'Pitchproof HD',pitchSmooth:0.01,autotune:0,autotuneSpeed:0.15,clipHardness:200,
micReverb:false,micReverbVol:0.75,micReverbDecay:1.1,micDrive:1,micHaas:0,micWider:0,micQuickHaas:0,
micReverbCounter:false,micReverbCounterThreshold:-30,mp3Vol:3,mp3DbBoost:0,
muteMicOnMp3:false,autoStopMp3OnMute:false,mp3Player2Enabled:false,_panPresetId:'off',_panRackJson:'',
micMuted:false,selfMonitor:false,selfMonitorVol:1,realMonTx:true,opusRealMon:true,opusHeadroom18:false,rrnoise:0,
opusFEC:true,opusDTX:false,opusComplexity:10,
eqBody:0,eqMud:0,eqPresence:0,eqBite:0,bassGain:0,trebleGain:0,
clipKnee:5,micCombinePos:false,micCombineHaas:false,micCombineWider:false,micCombineInHead:false,
preset1Active:false,preset2Active:false,
krystalEnabled:false,krystalDrive:0,krystalTone:4000,krystalMix:0,
krystalWDrive:0,krystalWTone:5000,krystalWMix:0.5,
debugMode:false,loudMax:false,loudDrive:80,loudPres:8,loudHP:150,antiOvertalk:false,aoDrive:18,aoDensity:0.75,aoCut:6,counterMode:'OFF',aoClipMode:'Hard',aoAutoEq:true,aoSpeed:'Normal',aoAggro:'Normal',aoSide:1.0,
_widerMono:false,_widerBypass:false,_widerLowHz:20,_qhRoute:'L+R',_polMode:'off',_pnpJson:''
};
var P_DEFAULTS=Object.assign({useMichSet:false,eqProOn:true,studioFxOn:false,eqProHP:75,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0},P);
function resetPToDefaults(){
  try{localStorage.removeItem('yex_params_v1');}catch(_){}
  Object.keys(P_DEFAULTS).forEach(function(k){P[k]=P_DEFAULTS[k];});
}
function refreshHookDOMFromP(){
  try{
    var root=document.getElementById('yex-root');
    if(root){
      root.querySelectorAll('input[type=range]').forEach(function(el){
        if(!el.id||!(el.id in P))return;
        var v=Number(P[el.id]);
        if(!isFinite(v))return;
        el.value=v;
        var mn=parseFloat(el.min),mx=parseFloat(el.max);
        if(isFinite(mn)&&isFinite(mx)&&mx>mn){
          el.style.setProperty('--value',Math.max(0,Math.min(100,((v-mn)/(mx-mn)*100)))+'%');
        }
        var ve=document.getElementById('v-'+el.id);
        if(ve){
          if(el.id==='bitrate'||el.id==='clipHardness'||el.id==='krystalTone'||el.id==='krystalWDrive'||el.id==='krystalWTone'||el.id==='loudDrive'||el.id==='loudPres'||el.id==='loudHP'||el.id==='opusComplexity'){ve.innerText=String(Math.round(v));}
          else if(el.id==='gain'){ve.innerText=v.toFixed(1)+' dB';}
          else if(el.id==='krystalDrive'){ve.innerText=Math.round(v)+' dB';}
          else if(el.id==='autotune'||el.id==='krystalMix'||el.id==='krystalWMix'){ve.innerText=v.toFixed(2);}
          else{ve.innerText=v.toFixed(3);}
        }
      });
      root.querySelectorAll('input[type=checkbox]').forEach(function(c){
        if(c.id&&c.id in P)c.checked=!!P[c.id];
      });
      root.querySelectorAll('select').forEach(function(s){
        if(s.id&&s.id in P)s.value=String(P[s.id]);
      });
      var b1=document.getElementById('btnPreset1');if(b1){b1.classList.toggle('gx-on',!!P.preset1Active);b1.style.background='';}
      var b2=document.getElementById('btnPreset2');if(b2){b2.classList.toggle('gx-on',!!P.preset2Active);b2.style.background='';}
      var bm=document.getElementById('btnMichSet');if(bm){bm.classList.toggle('gx-on',!!P.useMichSet);bm.style.background='';}
    }
    if(typeof window.__yexSyncTMUI==='function'){try{window.__yexSyncTMUI();}catch(_){}}
  }catch(_){}
}
window.opponentPanX=0;
window.opponentPanY=0;

function WK_FORCE(){class Force2CH extends AudioWorkletProcessor{constructor(){super();this._autoDetect=true;this._sumL=0;this._sumR=0;this._count=0;this._forceMono=false;this._sr=(typeof sampleRate!=='undefined'?sampleRate:48000);this.port.onmessage=function(e){if(e.data&&e.data.autoDetect!==undefined)this._autoDetect=e.data.autoDetect;}.bind(this);}process(inputs,outputs){var input=inputs[0],iL=input&&input[0],iR=(input&&input[1])||iL,oL=outputs[0]&&outputs[0][0],oR=outputs[0]&&outputs[0][1];if(!oL)return true;if(!iL){oL.fill(0);if(oR)oR.fill(0);return true;}var len=iL.length;if(this._autoDetect&&input&&input.length>1){for(var k=0;k<len;k+=4){var a=iL[k],b=iR[k];this._sumL+=a*a;this._sumR+=b*b;}this._count+=(len>>2);if(this._count>=((this._sr*0.3)>>2)){var rmsL=Math.sqrt(this._sumL/this._count),rmsR=Math.sqrt(this._sumR/this._count);this._forceMono=(rmsL>0.004&&rmsR<rmsL*0.005);this._sumL=0;this._sumR=0;this._count=0;}}oL.set(iL);if(oR)oR.set(this._forceMono?iL:iR);return true;}}registerProcessor('force-2ch',Force2CH);}
function WK_POL(){
class PolarityProcessor extends AudioWorkletProcessor{
constructor(){super();this.gL=1;this.gR=1;this.port.onmessage=function(e){if(e.data.gL!==undefined)this.gL=e.data.gL;if(e.data.gR!==undefined)this.gR=e.data.gR;}.bind(this);}
process(inputs,outputs){
var i=inputs[0],o=outputs[0];
var iL=i&&i[0],iR=(i&&i.length>1)?i[1]:(iL||null);
var oL=o&&o[0],oR=o&&o.length>1?o[1]:null;
if(!iL){if(oL)for(var z=0;z<oL.length;z++)oL[z]=0;if(oR)for(var z2=0;z2<oR.length;z2++)oR[z2]=0;return true;}
for(var k=0;k<iL.length;k++){oL[k]=iL[k]*this.gL;if(oR)oR[k]=(iR?iR[k]:iL[k])*this.gR;}
return true;
}
}
registerProcessor('polarity-processor',PolarityProcessor);
}
function WK_PITCH(){class PitchProcessor extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.tr=1;this.cr=1;this.sm=0.01;this.sa=0.0008;this.mode=0;this.wet=0;this.dcXL=0;this.dcYL=0;this.dcXR=0;this.dcYR=0;this.lR=-1;this.c1=[1,0,0,0,0];this.c2=[1,0,0,0,0];this.s1L=[0,0,0,0];this.s2L=[0,0,0,0];this.s1R=[0,0,0,0];this.s2R=[0,0,0,0];this.bs=16384;this.bm=16383;this.bL=new Float32Array(this.bs);this.bR=new Float32Array(this.bs);this.bM=new Float32Array(this.bs);this.wp=0;this.d=Math.round(this.sr*0.02);this.dOld=this.d;this.dNew=this.d;this.inX=false;this.xp=0;this.xf=384;this.yc=0;this.yBuf=new Float32Array(800);this.yCm=new Float32Array(400);this.T0=320;this.conf=0;this.tH0=320;this.tH1=320;this.tH2=320;this.N=2048;this.H=512;this.H2=1025;this.rev=new Uint16Array(2048);for(var i=0;i<2048;i++){var r=0,v=i;for(var b=0;b<11;b++){r=(r<<1)|(v&1);v>>=1;}this.rev[i]=r;}this.cosT=new Float32Array(1024);this.sinT=new Float32Array(1024);for(var k=0;k<1024;k++){var a=2*Math.PI*k/2048;this.cosT[k]=Math.cos(a);this.sinT[k]=Math.sin(a);}this.win=new Float32Array(2048);for(var n=0;n<2048;n++)this.win[n]=0.5*(1-Math.cos(2*Math.PI*n/2048));this.re=new Float32Array(2048);this.im=new Float32Array(2048);this.mag=new Float32Array(1025);this.ph=new Float32Array(1025);this.frq=new Float32Array(1025);this.oRe=new Float32Array(1025);this.oIm=new Float32Array(1025);this.pks=new Uint16Array(1025);this.pkOf=new Uint16Array(1025);this.rot=new Float32Array(1025);this.jpDone=new Uint8Array(1025);this.logM=new Float32Array(1025);this.env1=new Float32Array(1025);this.env=new Float32Array(1025);var mkCh=function(){return{inR:new Float32Array(2048),outR:new Float32Array(2048),pPh:new Float32Array(1025),pMg:new Float32Array(1025),sPh:new Float32Array(1025)};};this.chL=mkCh();this.chR=mkCh();this.fvPos=0;this.fvHop=0;this.port.onmessage=function(e){var d=e.data;if(!d)return;if(d.targetRatio!==undefined)this.tr=Math.max(0.25,Math.min(4,d.targetRatio));if(d.smooth!==undefined){this.sm=Math.max(0.001,Math.min(0.5,d.smooth));this.sa=Math.max(0.00012,Math.min(0.02,this.sm*0.08));}if(d.mode!==undefined){var nm=d.mode==='Vocoder Pro'?1:(d.mode==='Voz Natural'?2:0);if(nm!==this.mode){this.mode=nm;this.inX=false;this.chL.outR.fill(0);this.chR.outR.fill(0);this.chL.sPh.fill(0);this.chR.sPh.fill(0);}}}.bind(this);}mkBq(fc,q,out){var w0=2*Math.PI*fc/this.sr,cw=Math.cos(w0),sw=Math.sin(w0),al=sw/(2*q),a0=1+al;out[0]=((1-cw)*0.5)/a0;out[1]=(1-cw)/a0;out[2]=out[0];out[3]=(-2*cw)/a0;out[4]=(1-al)/a0;}updLP(r){if(Math.abs(r-this.lR)<0.015)return;this.lR=r;if(r<=1.03)return;var fc=Math.max(1500,Math.min(this.sr*0.44,(this.sr*0.43)/r));this.mkBq(fc,0.5411961,this.c1);this.mkBq(fc,1.3065630,this.c2);}bq(x,c,s){var y=c[0]*x+c[1]*s[0]+c[2]*s[1]-c[3]*s[2]-c[4]*s[3];s[1]=s[0];s[0]=x;s[3]=s[2];s[2]=y;return y;}rd(buf,delay){var pos=this.wp-delay,i1=Math.floor(pos),f=pos-i1,bm=this.bm;var y0=buf[(i1-1)&bm],y1=buf[i1&bm],y2=buf[(i1+1)&bm],y3=buf[(i1+2)&bm];var c1=0.5*(y2-y0),c2=y0-2.5*y1+2*y2-0.5*y3,c3=0.5*(y3-y0)+1.5*(y1-y2);return((c3*f+c2)*f+c1)*f+y1;}runYin(){var yB=this.yBuf,bM=this.bM,bm=this.bm,wp=this.wp,en=0;for(var i=0;i<800;i++){var idx=(wp-1599+i*2)&bm,v=0.5*(bM[idx]+bM[(idx+1)&bm]);yB[i]=v;en+=v*v;}if(en<0.008){this.conf*=0.7;return;}var cm=this.yCm,W=380,rSum=0,bestT=0,bestV=10;cm[0]=1;for(var tau=1;tau<=380;tau++){var diff=0;for(var j=0;j<W;j+=2){var df=yB[j]-yB[j+tau];diff+=df*df;}rSum+=diff;var val=rSum>1e-9?(diff*tau/rSum):1;cm[tau]=val;if(tau>=30&&val<bestV){bestV=val;bestT=tau;}}var pick=0;for(var t=30;t<=378;t++){if(cm[t]<0.18){while(t+1<=379&&cm[t+1]<cm[t])t++;pick=t;bestV=cm[t];break;}}if(!pick)pick=bestT;if(pick<30||bestV>0.55){this.conf*=0.6;return;}var ref=pick;if(pick>30&&pick<380){var s0=cm[pick-1],s1=cm[pick],s2=cm[pick+1],dn=2*(s0-2*s1+s2);if(Math.abs(dn)>1e-9){var dl=(s0-s2)/dn;if(dl>-0.5&&dl<0.5)ref=pick+dl;}}var raw=ref*2;this.tH0=this.tH1;this.tH1=this.tH2;this.tH2=raw;var a=this.tH0,b=this.tH1,c=this.tH2;var med=a>b?(b>c?b:(a>c?c:a)):(a>c?a:(b>c?c:b));this.conf=Math.max(0,Math.min(1,1-bestV));if(this.conf>0.45)this.T0=this.T0?(this.T0*0.3+med*0.7):med;}findJump(dOld,sign,minJ,maxJ,cLen){var bm=this.bm,bM=this.bM,pOld=Math.floor(this.wp-dOld);var lo=minJ,hi=maxJ,step=4;if(this.conf>0.52&&this.T0>=64&&this.T0<=780){var tgt=Math.max(minJ,Math.round(this.sr*0.018));var km=Math.max(1,Math.round(tgt/this.T0));var cand=Math.round(km*this.T0);while(cand<minJ&&cand+this.T0<=maxJ){km++;cand=Math.round(km*this.T0);}if(cand>maxJ&&km>1){km--;cand=Math.round(km*this.T0);}var hw=Math.max(18,Math.round(this.T0*0.18));lo=Math.max(minJ,cand-hw);hi=Math.min(maxJ,cand+hw);step=2;}var eA=0;for(var m=0;m<cLen;m+=3){var va=bM[(pOld+m)&bm];eA+=va*va;}if(eA<1e-7)return Math.round(0.5*(lo+hi));var best=lo,bestS=-2;for(var lg=lo;lg<=hi;lg+=step){var pNew=pOld-sign*lg,num=0,eB=0;for(var m2=0;m2<cLen;m2+=3){var a2=bM[(pOld+m2)&bm],b2=bM[(pNew+m2)&bm];num+=a2*b2;eB+=b2*b2;}var sc=num/Math.sqrt(eA*eB+1e-9);if(sc>bestS){bestS=sc;best=lg;}}var fLo=Math.max(lo,best-step),fHi=Math.min(hi,best+step),best2=best,bestS2=-2,eA2=0;for(var m3=0;m3<cLen;m3+=2){var va2=bM[(pOld+m3)&bm];eA2+=va2*va2;}for(var lg2=fLo;lg2<=fHi;lg2++){var pNew2=pOld-sign*lg2,num2=0,eB2=0;for(var m4=0;m4<cLen;m4+=2){var a3=bM[(pOld+m4)&bm],b3=bM[(pNew2+m4)&bm];num2+=a3*b3;eB2+=b3*b3;}var sc2=num2/Math.sqrt(eA2*eB2+1e-9);if(sc2>bestS2){bestS2=sc2;best2=lg2;}}return best2;}fft(re,im,inv){var N=2048,rev=this.rev,cT=this.cosT,sT=this.sinT;for(var i=0;i<N;i++){var j=rev[i];if(i<j){var tr=re[i];re[i]=re[j];re[j]=tr;var ti=im[i];im[i]=im[j];im[j]=ti;}}var sg=inv?1:-1;for(var sz=2;sz<=N;sz<<=1){var hf=sz>>1,st=N/sz;for(var s=0;s<N;s+=sz){for(var k=0;k<hf;k++){var tw=k*st,wr=cT[tw],wi=sg*sT[tw],i1=s+k,i2=i1+hf;var vr=re[i2]*wr-im[i2]*wi,vi=re[i2]*wi+im[i2]*wr;re[i2]=re[i1]-vr;im[i2]=im[i1]-vi;re[i1]+=vr;im[i1]+=vi;}}}if(inv){var iv=1/N;for(var m=0;m<N;m++){re[m]*=iv;im[m]*=iv;}}}runVoc(ch,r,useFmt){var N=2048,H2=1025,win=this.win,re=this.re,im=this.im,pos=this.fvPos;for(var n=0;n<N;n++){re[n]=ch.inR[(pos+n)&2047]*win[n];im[n]=0;}this.fft(re,im,false);var mag=this.mag,ph=this.ph,frq=this.frq,pPh=ch.pPh,pMg=ch.pMg,sPh=ch.sPh;var pi=Math.PI,tpi=2*pi,ex=pi*0.5,flx=0,mSum=0;for(var k=0;k<H2;k++){var rk=re[k],ik=im[k],mg=Math.sqrt(rk*rk+ik*ik),p=Math.atan2(ik,rk);mag[k]=mg;ph[k]=p;var df=mg-pMg[k];if(df>0)flx+=df;mSum+=mg;var dp=p-pPh[k]-k*ex;while(dp>pi)dp-=tpi;while(dp<-pi)dp+=tpi;frq[k]=k+dp/ex;pPh[k]=p;pMg[k]=mg;}var isTr=(mSum>0.01&&(flx/mSum)>0.42);var pks=this.pks,pCnt=0;for(var k2=1;k2<1024;k2++){if(mag[k2]>mag[k2-1]&&mag[k2]>=mag[k2+1])pks[pCnt++]=k2;}if(pCnt===0)pks[pCnt++]=1;var pkOf=this.pkOf,cur=0;for(var k3=0;k3<H2;k3++){while(cur+1<pCnt&&(k3-pks[cur])>(pks[cur+1]-k3))cur++;pkOf[k3]=pks[cur];}if(useFmt){var lm=this.logM,e1=this.env1,env=this.env,rad=8;for(var f=0;f<H2;f++)lm[f]=Math.log(mag[f]+1e-6);var acc=0;for(var f1=0;f1<H2;f1++){var a0=f1-rad-1,a1=f1+rad;if(f1===0){acc=0;for(var z=0;z<=rad;z++)acc+=lm[z];}else{if(a1<H2)acc+=lm[a1];if(a0>=0)acc-=lm[a0];}var cnt=Math.min(H2-1,a1)-Math.max(0,f1-rad)+1;e1[f1]=acc/cnt;}for(var f2=0;f2<H2;f2++){var b0=f2-rad-1,b1=f2+rad;if(f2===0){acc=0;for(var z2=0;z2<=rad;z2++)acc+=e1[z2];}else{if(b1<H2)acc+=e1[b1];if(b0>=0)acc-=e1[b0];}var cnt2=Math.min(H2-1,b1)-Math.max(0,f2-rad)+1;env[f2]=acc/cnt2;}}var oRe=this.oRe,oIm=this.oIm,rot=this.rot,jpD=this.jpDone;oRe.fill(0);oIm.fill(0);jpD.fill(0);for(var pi2=0;pi2<pCnt;pi2++){var pk=pks[pi2],jp=Math.round(pk*r);if(jp<1||jp>1023){rot[pk]=0;continue;}if(!jpD[jp]){jpD[jp]=1;var np=isTr?ph[pk]:(sPh[jp]+frq[pk]*r*ex);while(np>pi)np-=tpi;while(np<-pi)np+=tpi;sPh[jp]=np;}rot[pk]=sPh[jp]-ph[pk];}for(var k4=1;k4<1024;k4++){var p0=pkOf[k4],jp0=Math.round(p0*r),j=jp0+(k4-p0);if(j<1||j>1023)continue;var mv=mag[k4];if(useFmt){var dl2=this.env[j]-this.env[k4];if(dl2>1.35)dl2=1.35;else if(dl2<-1.35)dl2=-1.35;mv*=Math.exp(dl2);}var op=ph[k4]+rot[p0];oRe[j]+=mv*Math.cos(op);oIm[j]+=mv*Math.sin(op);}re[0]=0;im[0]=0;re[1024]=0;im[1024]=0;for(var k5=1;k5<1024;k5++){re[k5]=oRe[k5];im[k5]=oIm[k5];re[2048-k5]=oRe[k5];im[2048-k5]=-oIm[k5];}this.fft(re,im,true);var g=0.6666667;for(var n2=0;n2<N;n2++){ch.outR[(pos+n2)&2047]+=re[n2]*win[n2]*g;}}process(inp,out){var i=inp[0],o=out[0];if(!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;var len=iL.length,bm=this.bm,sr=this.sr,bL=this.bL,bR=this.bR,bM=this.bM;if(this.wet<0.0001&&Math.abs(this.tr-1)<0.0004&&Math.abs(this.cr-1)<0.0004){this.wet=0;this.cr=1;this.inX=false;oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var isSt=false;if(iR&&iR!==iL){for(var q=0;q<len;q+=8){if(Math.abs(iL[q]-iR[q])>1e-5){isSt=true;break;}}}for(var k=0;k<len;k++){var sL=iL[k],sR=iR?iR[k]:sL;this.cr+=(this.tr-this.cr)*this.sa;if(Math.abs(this.tr-this.cr)<0.00005)this.cr=this.tr;var r=this.cr;var wt=Math.abs(r-1)<0.0004?0:1;this.wet+=(wt-this.wet)*0.02;var dcL=sL-this.dcXL+0.9965*this.dcYL;this.dcXL=sL;this.dcYL=dcL;var dcR=sR-this.dcXR+0.9965*this.dcYR;this.dcXR=sR;this.dcYR=dcR;var fL=dcL,fR=dcR;if(r>1.03){this.updLP(r);fL=this.bq(this.bq(dcL,this.c1,this.s1L),this.c2,this.s2L);fR=this.bq(this.bq(dcR,this.c1,this.s1R),this.c2,this.s2R);}bL[this.wp]=fL;bR[this.wp]=fR;bM[this.wp]=0.5*(fL+fR);if(this.mode===0){this.yc++;if(this.yc>=512){this.yc=0;this.runYin();}if(this.wet<0.0001&&wt===0){this.wet=0;this.inX=false;this.d=Math.round(sr*0.02);oL[k]=sL;if(oR)oR[k]=sR;this.wp=(this.wp+1)&bm;continue;}var dd=1-r;var xfT=this.conf>0.52&&this.T0>=64?Math.round(this.T0):480;while(xfT<200)xfT+=Math.max(64,Math.round(this.T0));if(xfT>640)xfT=640;var cLen=Math.max(256,Math.min(512,xfT));var minJ=Math.max(Math.round(sr*0.014),Math.ceil(Math.abs(dd)*xfT)+192);var maxJ=minJ+Math.round(sr*0.018);var dTrigUp=Math.max(cLen+32,Math.ceil(Math.max(0,(r-1)*xfT))+32);var dTrigDn=maxJ+cLen+32;if(!this.inX){if(r>1&&this.d<=dTrigUp){var lg=this.findJump(this.d,1,minJ,maxJ,cLen);this.dOld=this.d;this.dNew=this.d+lg;this.xf=xfT;this.xp=0;this.inX=true;}else if(r<1&&this.d>=dTrigDn){var lg2=this.findJump(this.d,-1,minJ,maxJ,cLen);this.dOld=this.d;this.dNew=this.d-lg2;this.xf=xfT;this.xp=0;this.inX=true;}}var yL,yR;if(this.inX){var w=0.5-0.5*Math.cos(Math.PI*(this.xp/this.xf)),w0=1-w;yL=this.rd(bL,this.dOld)*w0+this.rd(bL,this.dNew)*w;yR=this.rd(bR,this.dOld)*w0+this.rd(bR,this.dNew)*w;this.dOld+=dd;this.dNew+=dd;this.xp++;if(this.xp>=this.xf||this.dOld<8||this.dNew<8||this.dOld>this.bs-32||this.dNew>this.bs-32){this.d=Math.max(32,Math.min(this.bs-64,this.dNew));this.inX=false;}}else{this.d=Math.max(8,Math.min(this.bs-32,this.d));yL=this.rd(bL,this.d);yR=this.rd(bR,this.d);this.d+=dd;}var dry=1-this.wet;oL[k]=sL*dry+yL*this.wet;if(oR)oR[k]=sR*dry+yR*this.wet;}else{var fp=this.fvPos;this.chL.inR[fp]=dcL;this.chR.inR[fp]=dcR;var vL=this.chL.outR[fp],vR=isSt?this.chR.outR[fp]:vL;this.chL.outR[fp]=0;this.chR.outR[fp]=0;this.fvPos=(fp+1)&2047;this.fvHop++;if(this.fvHop>=512){this.fvHop=0;if(this.wet>0.0001||wt>0){var uf=(this.mode===2);this.runVoc(this.chL,r,uf);if(isSt)this.runVoc(this.chR,r,uf);}}if(this.wet<0.0001&&wt===0){this.wet=0;oL[k]=sL;if(oR)oR[k]=sR;}else{var dry2=1-this.wet;oL[k]=sL*dry2+vL*this.wet;if(oR)oR[k]=sR*dry2+vR*this.wet;}}this.wp=(this.wp+1)&bm;}return true;}}registerProcessor('pitch-processor',PitchProcessor);}
function WK_AT(){
class AutoTuneProcessor extends AudioWorkletProcessor{
constructor(){
super();
this.bs=4096;this.dl=new Float32Array(this.bs);this.dr=new Float32Array(this.bs);
this.wp=0;this.ph=0;this.db=new Float32Array(2048);this.dw=0;this.dc=0;
this.am=0;this.sp=0.15;this.rt=1;this.tg=1;this.sr=sampleRate;
this.lastNote=0;this.stableFrames=0;
this.port.onmessage=function(e){
if(e.data.amount!==undefined)this.am=e.data.amount;
if(e.data.speed!==undefined)this.sp=e.data.speed;
}.bind(this);
}
detectPitch(){
var n=2048,d=this.db,sr=this.sr;
var rms=0;for(var k=0;k<n;k++)rms+=d[k]*d[k];
rms=Math.sqrt(rms/n);
if(rms<0.012)return 0;
var ml=Math.floor(sr/1000),xl=Math.floor(sr/80);
var bl=0,bc=0;
for(var l=ml;l<xl;l++){var c=0;for(var k2=0;k2<n-l;k2+=2)c+=d[k2]*d[k2+l];if(c>bc){bc=c;bl=l;}}
if(bl===0)return 0;
return sr/bl;
}
process(inp,out){
var i=inp[0],o=out[0];
if(!i||!i.length)return true;
var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;
if(!iL||!oL)return true;
if(this.am<=0.001){oL.set(iL);if(oR)oR.set(iR||iL);return true;}
for(var k=0;k<iL.length;k++){this.db[this.dw]=iL[k];this.dw=(this.dw+1)%2048;}
this.dc+=iL.length;
if(this.dc>=1024){
this.dc=0;
var f=this.detectPitch();
if(f>70&&f<1200){
var midi=69+12*Math.log2(f/440);
var sn=Math.round(midi);
var tf=440*Math.pow(2,(sn-69)/12);
if(sn===this.lastNote){this.stableFrames++;}
else{this.stableFrames=0;this.lastNote=sn;}
if(this.stableFrames>=3){this.tg=f/tf;}
}else{this.tg=1;this.stableFrames=0;}
}
if(this.am<=0.001){for(var k2=0;k2<iL.length;k2++){oL[k2]=iL[k2];if(oR)oR[k2]=iR[k2];}return true;}
var fr=1+(this.tg-1)*this.am;
this.rt+=(fr-this.rt)*this.sp;
var sh=this.rt-1,hh=this.bs/2;
for(var k3=0;k3<iL.length;k3++){
this.dl[this.wp]=iL[k3];this.dr[this.wp]=iR?iR[k3]:iL[k3];
this.ph+=sh;
while(this.ph>=this.bs)this.ph-=this.bs;
while(this.ph<0)this.ph+=this.bs;
var p1=this.ph,p2=(this.ph+hh)%this.bs;
var rp1=(this.wp-Math.floor(p1)+this.bs)%this.bs;
var rp2=(this.wp-Math.floor(p2)+this.bs)%this.bs;
var w1=0.5-0.5*Math.cos(2*Math.PI*p1/this.bs);
var w2=0.5-0.5*Math.cos(2*Math.PI*p2/this.bs);
oL[k3]=this.dl[rp1]*w1+this.dl[rp2]*w2;
if(oR)oR[k3]=this.dr[rp1]*w1+this.dr[rp2]*w2;
this.wp=(this.wp+1)%this.bs;
}
return true;
}
}
registerProcessor('autotune-processor',AutoTuneProcessor);
}
function WK_CLIP(){class HybridClipProcessor extends AudioWorkletProcessor{static get parameterDescriptors(){return[{name:'drive',defaultValue:1,minValue:0.01,maxValue:1e6,automationRate:'k-rate'},{name:'hardness',defaultValue:0.5,minValue:0,maxValue:1,automationRate:'k-rate'},{name:'knee',defaultValue:0.2,minValue:0,maxValue:1,automationRate:'k-rate'}];}process(inp,out,par){var i=inp[0],o=out[0];if(!i||!i.length){for(var c=0;c<o.length;c++)o[c].fill(0);return true;}var dv=par.drive[0],iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;var len=iL.length;for(var k=0;k<len;k++){var l=iL[k]*dv;if(l!==l)l=0;else if(l>32)l=32;else if(l<-32)l=-32;oL[k]=l;if(oR){var r=(iR?iR[k]:iL[k])*dv;if(r!==r)r=0;else if(r>32)r=32;else if(r<-32)r=-32;oR[k]=r;}}return true;}}registerProcessor('hybrid-clip-processor',HybridClipProcessor);}
function WK_MAX(){class StereoMaxProcessor extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.on=false;this.drv=Math.pow(10,18/20);this.pBoost=1;this.dens=0.75;this.sideG=1.0;this.env=0.01;this.att=1-Math.exp(-1/(0.0015*this.sr));this.rel=1-Math.exp(-1/(0.05*this.sr));this.dcXL=0;this.dcYL=0;this.dcXR=0;this.dcYR=0;this.port.onmessage=function(e){var d=e.data;if(!d)return;if(d.on!==undefined)this.on=!!d.on;if(d.driveDb!==undefined)this.drv=Math.pow(10,Math.max(-24,Math.min(48,d.driveDb))/20);if(d.powerBoostDb!==undefined)this.pBoost=Math.pow(10,Math.max(-24,Math.min(36,d.powerBoostDb))/20);if(d.density!==undefined)this.dens=Math.max(0,Math.min(1,d.density));if(d.sideBoost!==undefined)this.sideG=Math.max(1,Math.min(1.8,d.sideBoost));}.bind(this);}process(inp,out){var i=inp[0],o=out[0];if(!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;if(!this.on){oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var len=iL.length,drv=this.drv*this.pBoost,dens=this.dens,sg=this.sideG,doSide=sg>1.01,doDens=dens>0.01;var att=this.att,rel=this.rel,env=this.env,dcXL=this.dcXL,dcYL=this.dcYL,dcXR=this.dcXR,dcYR=this.dcYR;for(var k=0;k<len;k++){var sL=iL[k];if(sL!==sL)sL=0;var sR=iR?iR[k]:sL;if(sR!==sR)sR=0;var xL=sL-dcXL+0.995*dcYL;dcXL=sL;dcYL=xL;var xR=sR-dcXR+0.995*dcYR;dcXR=sR;dcYR=xR;if(doSide){var mid=0.5*(xL+xR),sid=0.5*(xL-xR)*sg;xL=mid+sid;xR=mid-sid;}var aL=xL<0?-xL:xL,aR=xR<0?-xR:xR,pk=aL>aR?aL:aR;env+=(pk-env)*(pk>env?att:rel);var g=drv;if(doDens){if(env>0.0025){var rawG=0.65/(env+0.008);if(rawG<1)rawG=1;if(rawG>14)rawG=14;g*=(1+(rawG-1)*dens);}else{var r0=env*450;if(r0>1)r0=1;g*=(r0*r0);}}xL*=g;xR*=g;if(xL>32)xL=32;else if(xL<-32)xL=-32;if(xR>32)xR=32;else if(xR<-32)xR=-32;oL[k]=xL===xL?xL:0;if(oR)oR[k]=xR===xR?xR:0;}this.env=env;this.dcXL=dcXL;this.dcYL=dcYL;this.dcXR=dcXR;this.dcYR=dcYR;return true;}}registerProcessor('stereo-max',StereoMaxProcessor);}
function WK_SHAKAZ_TAP(){class ShakazF32Tap extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.step=this.sr/48000;this.phase=0;this.prevL=0;this.prevR=0;this.buf=new Float32Array(1920);this.idx=0;this.active=true;this.port.onmessage=function(e){if(e&&e.data&&e.data.active!==undefined)this.active=!!e.data.active;}.bind(this);}process(inp,out){var i=inp[0],o=out[0];if(o){for(var c=0;c<o.length;c++)o[c].fill(0);}if(!this.active||!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL;if(!iL)return true;var len=iL.length,buf=this.buf,idx=this.idx;if(Math.abs(this.sr-48000)<10){for(var k=0;k<len;k++){var l=iL[k];if(l!==l)l=0;var r=iR?iR[k]:l;if(r!==r)r=0;buf[idx++]=l;buf[idx++]=r;if(idx>=1920){var copy=new Float32Array(buf);this.port.postMessage(copy,[copy.buffer]);idx=0;}}}else{var step=this.step,ph=this.phase,pL=this.prevL,pR=this.prevR;while(ph<len){var i0=ph|0,frac=ph-i0;var aL=i0===0?pL:iL[i0-1],bL=iL[i0];var aR=i0===0?pR:(iR?iR[i0-1]:aL),bR=iR?iR[i0]:bL;var sL=aL+(bL-aL)*frac,sR=aR+(bR-aR)*frac;if(sL!==sL)sL=0;if(sR!==sR)sR=0;buf[idx++]=sL;buf[idx++]=sR;if(idx>=1920){var cp=new Float32Array(buf);this.port.postMessage(cp,[cp.buffer]);idx=0;}ph+=step;}this.phase=ph-len;this.prevL=iL[len-1]||0;this.prevR=(iR?iR[len-1]:this.prevL)||0;}this.idx=idx;return true;}}registerProcessor('shakaz-f32-tap',ShakazF32Tap);}
function WK_RN(){class RNNoiseLike extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.amount=0;this.enabled=false;this.boostDb=0;var N=512,half=256;this.N=N;this.half=half;this.mask=511;this.rev=new Uint16Array(N);for(var i=0;i<N;i++){var r=0,v=i;for(var b=0;b<9;b++){r=(r<<1)|(v&1);v>>=1;}this.rev[i]=r;}this.cosT=new Float32Array(half);this.sinT=new Float32Array(half);for(var k=0;k<half;k++){var a=2*Math.PI*k/N;this.cosT[k]=Math.cos(a);this.sinT[k]=Math.sin(a);}this.win=new Float32Array(N);for(var n=0;n<N;n++)this.win[n]=Math.sqrt(0.5*(1-Math.cos(2*Math.PI*(n+0.5)/N)));this.edges=[0,2,4,6,8,11,14,18,23,29,36,45,56,70,87,108,134,166,206,257];this.nB=19;this.noise=new Float32Array(19);this.noise.fill(1e-9);this.sE=new Float32Array(19);this.minA=new Float32Array(19);this.minB=new Float32Array(19);this.pSnr=new Float32Array(19);this.pG=new Float32Array(19);this.bG=new Float32Array(19);this.bG2=new Float32Array(19);this.bE=new Float32Array(19);this.binG=new Float32Array(257);this.pG.fill(1);this.minA.fill(1e9);this.minB.fill(1e9);this.fCnt=0;this.minAge=0;this.vad=1;this.hang=24;this.re=new Float32Array(N);this.im=new Float32Array(N);this.inL=new Float32Array(N);this.outL=new Float32Array(N);this.inR=new Float32Array(N);this.outR=new Float32Array(N);this.pos=0;this.hop=0;var w0=2*Math.PI*65/this.sr,cw=Math.cos(w0),sw=Math.sin(w0),al=sw/1.41421356,a0=1+al;this.hb0=((1+cw)*0.5)/a0;this.hb1=-(1+cw)/a0;this.hb2=this.hb0;this.ha1=(-2*cw)/a0;this.ha2=(1-al)/a0;this.hx1L=0;this.hx2L=0;this.hy1L=0;this.hy2L=0;this.hx1R=0;this.hx2R=0;this.hy1R=0;this.hy2R=0;this.port.onmessage=function(e){if(!e.data)return;var wasOn=this.enabled&&this.amount>0.001;if(e.data.amount!==undefined){this.amount=Math.max(0,Math.min(1,Number(e.data.amount)||0));this.enabled=this.amount>0.001;}if(e.data.enabled!==undefined)this.enabled=!!e.data.enabled&&this.amount>0.001;if(e.data.boostDb!==undefined)this.boostDb=Math.max(0,Math.min(90,Number(e.data.boostDb)||0));if(this.enabled&&!wasOn){this.fCnt=0;this.minAge=0;this.vad=1;this.hang=24;this.hop=0;this.noise.fill(1e-9);this.sE.fill(0);this.outL.fill(0);this.outR.fill(0);this.minA.fill(1e9);this.minB.fill(1e9);this.pG.fill(1);this.pSnr.fill(1);}}.bind(this);}fft(re,im,inv){var N=this.N,rev=this.rev,cT=this.cosT,sT=this.sinT;for(var i=0;i<N;i++){var j=rev[i];if(i<j){var tr=re[i];re[i]=re[j];re[j]=tr;var ti=im[i];im[i]=im[j];im[j]=ti;}}var sg=inv?1:-1;for(var sz=2;sz<=N;sz<<=1){var hf=sz>>1,st=N/sz;for(var s=0;s<N;s+=sz){for(var k=0;k<hf;k++){var tw=k*st,wr=cT[tw],wi=sg*sT[tw],i1=s+k,i2=i1+hf;var vr=re[i2]*wr-im[i2]*wi,vi=re[i2]*wi+im[i2]*wr;re[i2]=re[i1]-vr;im[i2]=im[i1]-vi;re[i1]+=vr;im[i1]+=vi;}}}if(inv){var iv=1/N;for(var m=0;m<N;m++){re[m]*=iv;im[m]*=iv;}}}runFrame(isSt){var N=this.N,mask=this.mask,win=this.win,re=this.re,im=this.im,pos=this.pos,inL=this.inL,outL=this.outL;var sqSum=0;for(var n=0;n<N;n++){var s=inL[(pos+n)&mask];sqSum+=s*s;re[n]=s*win[n];im[n]=0;}var frameRms=Math.sqrt(sqSum/N);this.fft(re,im,false);var edges=this.edges,nB=this.nB,bE=this.bE,sE=this.sE,noise=this.noise,minA=this.minA,minB=this.minB,pSnr=this.pSnr,pG=this.pG,bG=this.bG,bG2=this.bG2;var invN2=1/(N*N);for(var b=0;b<nB;b++){var k0=edges[b],k1=edges[b+1],sum=0;for(var k=k0;k<k1;k++){var rk=re[k],ik=im[k];sum+=rk*rk+ik*ik;}var eb0=(sum/(k1-k0))*invN2;bE[b]=eb0;sE[b]=this.fCnt===0?eb0:(sE[b]*0.78+eb0*0.22);}var sharpCnt=0;for(var bs=1;bs<nB-1;bs++){var nbMin=sE[bs-1]<sE[bs+1]?sE[bs-1]:sE[bs+1];if(sE[bs]>nbMin*6.0+1e-9)sharpCnt++;}var isTonal=(sharpCnt>=2);this.fCnt++;var amt=this.amount;var rmsMin=0.00040+amt*amt*0.0016;if(this.fCnt<=12){for(var b0=0;b0<nB;b0++){var e0=sE[b0];if(frameRms<0.040&&!isTonal){var seedN=e0*1.15;noise[b0]=this.fCnt===1?seedN:(noise[b0]*0.70+seedN*0.30);}if(e0<minA[b0])minA[b0]=e0;if(e0<minB[b0])minB[b0]=e0;}}else{this.minAge++;if(this.minAge>=95){this.minAge=0;for(var bm=0;bm<nB;bm++){var mRef=minA[bm]<minB[bm]?minA[bm]:minB[bm];if(mRef<1e8&&!isTonal){var capped=mRef*1.65;noise[bm]=noise[bm]*0.35+capped*0.65;}minA[bm]=minB[bm];minB[bm]=1e9;}}for(var b1=0;b1<nB;b1++){var e1=sE[b1];if(e1<minA[b1])minA[b1]=e1;if(e1<minB[b1])minB[b1]=e1;}}var vPow=0,nPow=0,vHit=0;for(var bv=1;bv<=13;bv++){var ebv=sE[bv],nbv=noise[bv]+1e-12;vPow+=ebv;nPow+=nbv;if(ebv>nbv*(2.6+amt*1.8))vHit++;}var vSnr=vPow/(nPow+1e-12),thr=1.95+amt*2.1,vadRaw=0;if(frameRms>rmsMin){vadRaw=(vSnr-thr)/(thr*1.15);if(vHit>=2&&vSnr>thr*0.85)vadRaw=vadRaw<0.86?0.86:vadRaw;if(isTonal&&vSnr>1.6)vadRaw=vadRaw<0.90?0.90:vadRaw;if(vadRaw<0)vadRaw=0;else if(vadRaw>1)vadRaw=1;}if(vadRaw>0.22){this.vad+=(vadRaw-this.vad)*0.88;this.hang=Math.round(42-amt*10);}else if(this.hang>0){this.hang--;var hv=this.vad*0.95;this.vad=hv>0.28?hv:0.28;}else{this.vad+=(vadRaw-this.vad)*0.28;}var silFloorDb=-(20+amt*38);var sFl=Math.pow(10,silFloorDb/20);var silGain=1;if(this.vad<0.28){var u=this.vad/0.28;u=u*u;silGain=sFl+(1-sFl)*u;}var beta=0.85+amt*1.65;var gActMin=Math.pow(10,-(6+amt*14)/20);for(var b2=0;b2<nB;b2++){var eb=bE[b2],se=sE[b2],nb=noise[b2]+1e-12,postS=se/nb;if(this.fCnt>12){if(se<nb)noise[b2]=nb*0.78+se*0.22;else if(this.vad<0.22&&postS<2.8&&!isTonal)noise[b2]=nb*0.90+se*0.10;var mCap=(minA[b2]<minB[b2]?minA[b2]:minB[b2])*2.1;if(mCap<1e7&&noise[b2]>mCap)noise[b2]=noise[b2]*0.86+mCap*0.14;}var post2=eb/(noise[b2]+1e-12);var xi=0.90*(pG[b2]*pG[b2]*pSnr[b2])+0.10*(post2>1?post2-1:0);if(xi<1e-6)xi=1e-6;pSnr[b2]=post2>120?120:post2;var bBeta=(b2<=13)?(beta*0.78):(beta*1.12);var xiEff=xi/bBeta,gW=xiEff/(xiEff+1);var gTgt=Math.sqrt(gW);if(this.vad>0.30&&b2>=0&&b2<=14&&post2>1.65){var prot=(post2-1.2)/1.8;if(prot>1)prot=1;if(prot>gTgt)gTgt=prot;}if(gTgt<gActMin)gTgt=gActMin;gTgt*=silGain;if(gTgt>1.0)gTgt=1.0;var sm=gTgt>pG[b2]?0.84:0.32;var gSm=pG[b2]+(gTgt-pG[b2])*sm;pG[b2]=gSm;bG[b2]=gSm;}bG2[0]=bG[0]*0.80+bG[1]*0.20;for(var b3=1;b3<nB-1;b3++)bG2[b3]=bG[b3-1]*0.20+bG[b3]*0.60+bG[b3+1]*0.20;bG2[nB-1]=bG[nB-2]*0.20+bG[nB-1]*0.80;var wetMix=Math.min(1.0,Math.sqrt(amt)*1.28),dryMix=1.0-wetMix;var binG=this.binG;for(var b4=0;b4<nB;b4++){var gCur=dryMix+wetMix*bG2[b4],kA=edges[b4],kB=edges[b4+1];for(var kk=kA;kk<kB;kk++)binG[kk]=gCur;}re[0]*=binG[0];im[0]=0;re[256]*=binG[256];im[256]=0;for(var k2=1;k2<256;k2++){var gk=binG[k2];re[k2]*=gk;im[k2]*=gk;re[512-k2]=re[k2];im[512-k2]=-im[k2];}this.fft(re,im,true);for(var n2=0;n2<N;n2++)outL[(pos+n2)&mask]+=re[n2]*win[n2];if(isSt){var inR=this.inR,outR=this.outR;for(var n3=0;n3<N;n3++){re[n3]=inR[(pos+n3)&mask]*win[n3];im[n3]=0;}this.fft(re,im,false);re[0]*=binG[0];im[0]=0;re[256]*=binG[256];im[256]=0;for(var k3=1;k3<256;k3++){var gk2=binG[k3];re[k3]*=gk2;im[k3]*=gk2;re[512-k3]=re[k3];im[512-k3]=-im[k3];}this.fft(re,im,true);for(var n4=0;n4<N;n4++)outR[(pos+n4)&mask]+=re[n4]*win[n4];}}process(inputs,outputs){var input=inputs[0],output=outputs[0];if(!input||!input.length)return true;var iL=input[0],iR=input.length>1?input[1]:iL,oL=output[0],oR=output.length>1?output[1]:null;if(!iL||!oL)return true;if(!this.enabled||this.amount<=0.001){oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var len=iL.length,isSt=false;if(iR&&iR!==iL){for(var q=0;q<len;q+=16){if(Math.abs(iL[q]-iR[q])>1e-5){isSt=true;break;}}}var inL=this.inL,outL=this.outL,inR=this.inR,outR=this.outR,mask=this.mask;var hb0=this.hb0,hb1=this.hb1,hb2=this.hb2,ha1=this.ha1,ha2=this.ha2;for(var i=0;i<len;i++){var sL=iL[i];if(sL!==sL)sL=0;var fL=hb0*sL+hb1*this.hx1L+hb2*this.hx2L-ha1*this.hy1L-ha2*this.hy2L;this.hx2L=this.hx1L;this.hx1L=sL;this.hy2L=this.hy1L;this.hy1L=fL;var p=this.pos;inL[p]=fL;var yL=outL[p];outL[p]=0;var yR=yL;if(isSt){var sR=iR[i];if(sR!==sR)sR=0;var fR=hb0*sR+hb1*this.hx1R+hb2*this.hx2R-ha1*this.hy1R-ha2*this.hy2R;this.hx2R=this.hx1R;this.hx1R=sR;this.hy2R=this.hy1R;this.hy1R=fR;inR[p]=fR;yR=outR[p];outR[p]=0;}oL[i]=yL;if(oR)oR[i]=yR;this.pos=(p+1)&mask;this.hop++;if(this.hop>=256){this.hop=0;this.runFrame(isSt);}}return true;}}registerProcessor('rnnoise-processor',RNNoiseLike);}

var NET={pcs:[],patchedLocal:0,patchedRemote:0,lastErr:'',status:'none',detail:''};
function opusPayloads(sdp){
var r=[];
(sdp||'').split(/\r?\n/).forEach(function(l){
if(l.indexOf('a=rtpmap:')===0&&l.toLowerCase().indexOf('opus/48000')!==-1){
var m=l.match(/a=rtpmap:(\d+)/);if(m)r.push(m[1]);
}
});
return r;
}
function opusFmtpLines(sdp){
var pts=opusPayloads(sdp);var out=[];
(sdp||'').split(/\r?\n/).forEach(function(l){
pts.forEach(function(pt){if(l.indexOf('a=fmtp:'+pt+' ')===0)out.push(l);});
});
return out;
}
function sdpHasStereo(sdp){
var f=opusFmtpLines(sdp);if(!f.length)return false;
return f.some(function(l){return /(^|[ ;])stereo=1/.test(l);});
}
function refreshNetStatus(){
var live=NET.pcs.filter(function(pc){try{return pc.connectionState!=='closed'&&pc.signalingState!=='closed';}catch(e){return false;}});
NET.pcs=live;
if(!live.length){NET.status='none';NET.detail='Sin llamada WebRTC todavía';return NET.status;}
var anyOk=false,anyBad=false,det=[];
live.forEach(function(pc,i){
var ls='',rs='';
try{ls=(pc.localDescription&&pc.localDescription.sdp)||'';}catch(e){}
try{rs=(pc.remoteDescription&&pc.remoteDescription.sdp)||'';}catch(e){}
if(!ls||!rs)return;
var lo=sdpHasStereo(ls),ro=sdpHasStereo(rs);
det.push('pc'+i+' local:'+(lo?'stereo=1':'MONO')+' remoto:'+(ro?'stereo=1':'MONO'));
if(ro)anyOk=true;else anyBad=true;
});
if(anyBad)NET.status='bad';else if(anyOk)NET.status='ok';else NET.status='none';
NET.detail=det.join(' | ')||'Negociando...';
return NET.status;
}

/*start3D*/function __yexInit3D(ctx,b){
if(!ctx||!b||b._sp3d||!b.mic3DInput||!b.micPanner||!b.micInHeadPanner)return;
try{
  try{b.mic3DInput.disconnect(b.micPanner);}catch(_){}
  ['micBaseX','micBaseY','micGainX','micGainY'].forEach(function(k){if(b[k]&&b[k].disconnect)try{b[k].disconnect();}catch(_){}});
  try{b.micPanner.panningModel='HRTF';}catch(_){b.micPanner.panningModel='equalpower';}
  b.micPanner.distanceModel='inverse';
  b.micPanner.refDistance=1.2;
  b.micPanner.maxDistance=10000;
  b.micPanner.rolloffFactor=0.20;
  b.micPanner.coneInnerAngle=360;
  b.micPanner.coneOuterAngle=0;
  b.micPanner.coneOuterGain=0;
  var ls=ctx.listener;
  if(ls){
    try{
      if(ls.positionX){ls.positionX.value=0;ls.positionY.value=0;ls.positionZ.value=0;}
      else if(ls.setPosition)ls.setPosition(0,0,0);
      if(ls.forwardX){ls.forwardX.value=0;ls.forwardY.value=0;ls.forwardZ.value=-1;ls.upX.value=0;ls.upY.value=1;ls.upZ.value=0;}
      else if(ls.setOrientation)ls.setOrientation(0,0,-1,0,1,0);
    }catch(_){}
  }
  // v10.15 Studio-grade Blauert directional EQ (clean, transparent, ZERO metallic comb distortion)
  var spHP=ctx.createBiquadFilter();spHP.type='highpass';spHP.frequency.value=25;spHP.Q.value=0.707;
  var spChest=ctx.createBiquadFilter();spChest.type='lowshelf';spChest.frequency.value=240;spChest.gain.value=0;
  var spBackMid=ctx.createBiquadFilter();spBackMid.type='peaking';spBackMid.frequency.value=1200;spBackMid.Q.value=0.9;spBackMid.gain.value=0;
  var spFrontPres=ctx.createBiquadFilter();spFrontPres.type='peaking';spFrontPres.frequency.value=3200;spFrontPres.Q.value=0.95;spFrontPres.gain.value=0;
  var spElev=ctx.createBiquadFilter();spElev.type='highshelf';spElev.frequency.value=7500;spElev.gain.value=0;
  var spShadowLP=ctx.createBiquadFilter();spShadowLP.type='lowpass';spShadowLP.frequency.value=20000;spShadowLP.Q.value=0.707;
  var spGain=ctx.createGain();spGain.gain.value=1;
  b.mic3DInput.connect(spHP);spHP.connect(spChest);spChest.connect(spBackMid);spBackMid.connect(spFrontPres);spFrontPres.connect(spElev);spElev.connect(spShadowLP);spShadowLP.connect(spGain);spGain.connect(b.micPanner);
  // Subtle in-phase rear room air only (<= 0.06 gain, NEVER out-of-phase comb slapback)
  var spRefLP=ctx.createBiquadFilter();spRefLP.type='lowpass';spRefLP.frequency.value=4800;spRefLP.Q.value=0.7;
  var spRefDL=ctx.createDelay(0.08);spRefDL.delayTime.value=0.018;
  var spRefDR=ctx.createDelay(0.08);spRefDR.delayTime.value=0.026;
  var spRefGL=ctx.createGain();spRefGL.gain.value=0;
  var spRefGR=ctx.createGain();spRefGR.gain.value=0;
  var spRefM=ctx.createChannelMerger(2);
  spShadowLP.connect(spRefLP);
  spRefLP.connect(spRefDL);spRefDL.connect(spRefGL);spRefGL.connect(spRefM,0,0);
  spRefLP.connect(spRefDR);spRefDR.connect(spRefGR);spRefGR.connect(spRefM,0,1);
  spRefM.connect(b.micInHeadPanner);
  b.spHP=spHP;b.spChest=spChest;b.spBackMid=spBackMid;b.spFrontPres=spFrontPres;b.spElev=spElev;b.spShadowLP=spShadowLP;b.spGain=spGain;
  b.spRefLP=spRefLP;b.spRefDL=spRefDL;b.spRefDR=spRefDR;b.spRefGL=spRefGL;b.spRefGR=spRefGR;b.spRefM=spRefM;
  b._sp3d=true;
}catch(e){yexErr('init3D',e);}
}
function __yexUpd3D(){
var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx)return;
if(!b._sp3d)__yexInit3D(ctx,b);if(!b._sp3d)return;
var p=P,t0=ctx.currentTime,tc=0.025;
var has3D=(p.micPosY!==0||p.micPosZ!==0||p.micAutoPan);
var ep=1+(p.micCombinePos?0.25:0);
var now=performance.now()*0.001;
var x=(p.micPosX||0)*ep;
var y=(p.micPosY||0)*ep;
var z=(p.micPosZ||0)*ep;
if(p.micAutoPan){
  x+=Math.sin(now*6.283185*(p.micXModSpeed||0.5))*Math.min(p.micXMod||0,8);
  y+=Math.sin(now*6.283185*(p.micYModSpeed||0.5))*Math.min(p.micYMod||0,8);
}
var nx=Math.max(-1,Math.min(1,x/10));
var ny=Math.max(-1,Math.min(1,y/10));
var nz=Math.max(-1,Math.min(1,z/10));
var up=Math.max(0,ny),dn=Math.max(0,-ny),fr=Math.max(0,nz),bk=Math.max(0,-nz);
// Near-field spherical HRTF coordinates: clear Up/Down/Front/Back localization without extreme distance attenuation
var px=nx*1.35+(bk>0.15&&Math.abs(nx)<0.05?(bk*0.08):0);
var py=ny*1.35;
var pz=nz>=0?-(1.20-fr*0.55):(0.35+bk*1.10);
var pn=b.micPanner;
if(pn){
  if(pn.positionX&&pn.positionX.setTargetAtTime){
    pn.positionX.setTargetAtTime(has3D?px:0,t0,tc);
    pn.positionY.setTargetAtTime(has3D?py:0,t0,tc);
    pn.positionZ.setTargetAtTime(has3D?pz:-1.20,t0,tc);
  }else if(pn.setPosition){
    try{pn.setPosition(has3D?px:0,has3D?py:0,has3D?pz:-1.20);}catch(_){}
  }
}
// Natural Blauert directional cues (gentle <= +/-3.8 dB shelves, LP >= 11 kHz -> crisp & intelligible!)
b.spHP.frequency.setTargetAtTime(25+up*50,t0,tc);
b.spChest.gain.setTargetAtTime(dn*3.0-up*2.2+fr*1.5-bk*1.2,t0,tc);
b.spBackMid.gain.setTargetAtTime(bk*1.4-up*1.0,t0,tc);
b.spFrontPres.gain.setTargetAtTime(fr*3.0-bk*2.8-dn*1.0,t0,tc);
b.spElev.gain.setTargetAtTime(up*3.8-dn*3.0-bk*2.2,t0,tc);
var lpB=bk>0?(20000-bk*8800):20000;
var lpD=dn>0?(20000-dn*5500):20000;
b.spShadowLP.frequency.setTargetAtTime(Math.max(11000,Math.min(lpB,lpD)),t0,tc);
var g3=Math.max(0.90,Math.min(1.24,1.0+fr*0.16-bk*0.08+up*0.04));
b.spGain.gain.setTargetAtTime(g3,t0,tc);
// Gentle in-phase rear room diffusion only when clearly behind listener
var rearAir=(bk>0.12)?(bk*0.055):0;
b.spRefGL.gain.setTargetAtTime(rearAir,t0,tc);
b.spRefGR.gain.setTargetAtTime(rearAir,t0,tc);
if(p.micAutoPan&&!window.__yex3DTimer){
  window.__yex3DTimer=setInterval(function(){
    if(window.__yex_killed||!P.micAutoPan){clearInterval(window.__yex3DTimer);window.__yex3DTimer=null;return;}
    __yexUpd3D();
  },50);
}else if(!p.micAutoPan&&window.__yex3DTimer){
  clearInterval(window.__yex3DTimer);window.__yex3DTimer=null;
}
}/*end3D*/

/*__LANDER_PAN_RACK_ENGINE_V1024__*/
window.__LANDER_PAN_PRESETS = [
  {id:'off', name:'OFF (Bypass)', cat:'base', cfg:{}},
  {id:'mono_panns_1', name:'#Mono panns (Wide)', cat:'3d', cfg:{stereoEnc:{on:true,az:157.96,el:63.26,roll:2.88,width:86.4,sn3d:true}}},
  {id:'mono_panns_2', name:'#Mono panns (Tight)', cat:'3d', cfg:{stereoEnc:{on:true,az:158.5,el:69.51,roll:0,width:25.92,sn3d:true}}},
  {id:'inhead_vumt', name:'inhead vumt', cat:'inhead', cfg:{vumt:{on:true,trimL:3.8,trimR:3.8,trimMid:0,trimSide:0,polL:true,polR:false,link:true,monitor:'stereo'}}},
  {id:'inhead_vumt_conc', name:'vumt concentrado', cat:'inhead', cfg:{vumt:{on:true,trimL:3.8,trimR:3.8,trimMid:0,trimSide:-2.0,polL:true,polR:false,link:true,monitor:'stereo'}}},
  {id:'combinar_atras', name:'combinar atras', cat:'inhead', cfg:{vumt:{on:true,trimL:4.2,trimR:4.2,trimMid:0,trimSide:0,polL:false,polR:false,link:true,monitor:'swap'}}},
  {id:'inhead_freepan', name:'inhead freepan', cat:'inhead', cfg:{polarity:{on:true,mode:'l'},quickHaas:{on:true,ms:1.2,stereoType:0}}},
  {id:'upfront', name:'upfront', cat:'upfront', cfg:{vumt:{on:true,trimL:6.9,trimR:12.4,trimMid:0,trimSide:0,polL:false,polR:false,link:false,monitor:'swap'}}},
  {id:'upfront_left', name:'upfront left', cat:'upfront', cfg:{vumt:{on:true,trimL:6.9,trimR:12.4,trimMid:0,trimSide:0,polL:false,polR:false,link:false,monitor:'swap'},quickHaas:{on:true,ms:-0.2,stereoType:0}}},
  {id:'upfront_right', name:'upfront right', cat:'upfront', cfg:{vumt:{on:true,trimL:6.9,trimR:12.4,trimMid:0,trimSide:0,polL:false,polR:false,link:false,monitor:'swap'},quickHaas:{on:true,ms:0.7,stereoType:0}}},
  {id:'left_d', name:'left d (Psypan)', cat:'side', cfg:{psypan:{on:true,width:0.3609,pan:0.1878,xitd:0.6241}}},
  {id:'right_d', name:'right d (Psypan)', cat:'side', cfg:{psypan:{on:true,width:0.4774,pan:0.7818,xitd:0.4511}}},
  {id:'middle_left', name:'middle left', cat:'side', cfg:{quickHaas:{on:true,ms:-4.6,stereoType:0}}},
  {id:'middle_right', name:'middle right', cat:'side', cfg:{quickHaas:{on:true,ms:4.5,stereoType:0}}},
  {id:'left_spot_r', name:'left spot #r', cat:'3d', cfg:{vumt:{on:true,trimL:7.6,trimR:-7.9,trimMid:0,trimSide:0,polL:true,polR:false,link:false,monitor:'stereo'},stereoEnc:{on:true,az:94.09,el:65.17,roll:47.52,width:57.6,sn3d:true}}},
  {id:'right_spot_rare_r', name:'right spot rare #r', cat:'3d', cfg:{vumt:{on:true,trimL:-7.9,trimR:7.6,trimMid:0,trimSide:0,polL:false,polR:true,link:false,monitor:'stereo'},stereoEnc:{on:true,az:-103.5,el:59.34,roll:146.88,width:63.36,sn3d:true}}},
  {id:'above_head_direct', name:'above head direct', cat:'above', cfg:{vumt:{on:true,trimL:7.2,trimR:7.2,trimMid:0,trimSide:-1.6,polL:true,polR:true,link:true,monitor:'swap'}}},
  {id:'under_head_direct', name:'under head direct', cat:'above', cfg:{effector:{on:true,bypass:false,x:0.5,y:0.1125}}},
  {id:'above_head_in_ears', name:'above head in ears', cat:'above', cfg:{vumt:{on:true,trimL:7.2,trimR:7.2,trimMid:0,trimSide:-1.6,polL:true,polR:true,link:true,monitor:'swap'},panipulator:{on:true,polL:true,polR:true,swap:true,mono:false,mix:100,outGainDb:2.0}}},
  {id:'above_left', name:'above left', cat:'above', cfg:{vumt:{on:true,trimL:-7.9,trimR:7.7,trimMid:0,trimSide:0,polL:true,polR:false,link:false,monitor:'swap'}}},
  {id:'above_right', name:'above right', cat:'above', cfg:{vumt:{on:true,trimL:7.7,trimR:-7.9,trimMid:0,trimSide:0,polL:false,polR:true,link:false,monitor:'swap'}}},
  {id:'above_ears', name:'above ears', cat:'above', cfg:{precedence:{on:true,delay:0.0}}},
  {id:'never_lose', name:'never lose', cat:'above', cfg:{quickHaas:{on:true,ms:-0.8,stereoType:3},effector:{on:true,bypass:false,x:0.8272,y:0.8313}}}
];

window.__landerDefaultPanCfg = function(){
  return {
    vumt:{on:false,trimL:0,trimR:0,trimMid:0,trimSide:0,polL:false,polR:false,link:true,monitor:'stereo'},
    stereoEnc:{on:false,az:0,el:0,roll:0,width:60,sn3d:true},
    psypan:{on:false,width:0.5,pan:0.5,xitd:0.5},
    quickHaas:{on:false,ms:0,stereoType:0},
    effector:{on:false,bypass:false,x:0.5,y:0.5},
    panipulator:{on:false,polL:false,polR:false,swap:false,mono:false,mix:100,outGainDb:0},
    polarity:{on:false,mode:'off'},
    precedence:{on:false,delay:0}
  };
};

window.__landerMergePanCfg = function(partial){
  var base = window.__landerDefaultPanCfg();
  if(!partial || typeof partial !== 'object') return base;
  Object.keys(base).forEach(function(k){
    if(partial[k] && typeof partial[k] === 'object'){
      Object.assign(base[k], partial[k]);
    }
  });
  return base;
};

window.__landerParsePanCfg = function(){
  try{
    if(typeof P === 'object' && P && P._panRackJson){
      return window.__landerMergePanCfg(JSON.parse(P._panRackJson));
    }
  }catch(_){}
  return window.__landerDefaultPanCfg();
};

window.__landerMatMul2 = function(B, A){
  return [
    B[0]*A[0] + B[1]*A[2], B[0]*A[1] + B[1]*A[3],
    B[2]*A[0] + B[3]*A[2], B[2]*A[1] + B[3]*A[3]
  ];
};

window.__landerCreatePanRack = function(ctx){
  var mkSt = function(n){ n.channelCount = 2; n.channelCountMode = 'explicit'; n.channelInterpretation = 'speakers'; return n; };
  var mkMat = function(){
    var inp = mkSt(ctx.createGain());
    var sp = ctx.createChannelSplitter(2);
    var mg = ctx.createChannelMerger(2);
    var gLL = ctx.createGain(), gRL = ctx.createGain(), gLR = ctx.createGain(), gRR = ctx.createGain();
    gLL.gain.value = 1; gRL.gain.value = 0; gLR.gain.value = 0; gRR.gain.value = 1;
    inp.connect(sp);
    sp.connect(gLL, 0); sp.connect(gRL, 1);
    sp.connect(gLR, 0); sp.connect(gRR, 1);
    gLL.connect(mg, 0, 0); gRL.connect(mg, 0, 0);
    gLR.connect(mg, 0, 1); gRR.connect(mg, 0, 1);
    return {inp:inp, sp:sp, mg:mg, gLL:gLL, gRL:gRL, gLR:gLR, gRR:gRR, out:mg};
  };
  var mkDel = function(){
    var sp = ctx.createChannelSplitter(2);
    var mg = ctx.createChannelMerger(2);
    var dL = ctx.createDelay(0.5); dL.delayTime.value = 0;
    var dR = ctx.createDelay(0.5); dR.delayTime.value = 0;
    sp.connect(dL, 0); sp.connect(dR, 1);
    dL.connect(mg, 0, 0); dR.connect(mg, 0, 1);
    return {sp:sp, mg:mg, dL:dL, dR:dR, inp:sp, out:mg};
  };
  var m1 = mkMat(); // VUMT x StereoEncoder x Psypan(ILD/Width)
  var d1 = mkDel(); // Psypan(X-ITD) + QuickHaas delay
  var m2 = mkMat(); // QuickHaas stereoType 0..3 + Effector(X,Y) matrix
  var fxFlt = mkSt(ctx.createBiquadFilter()); fxFlt.type = 'allpass'; fxFlt.frequency.value = 1200; fxFlt.Q.value = 0.707;
  var fxFlt2 = mkSt(ctx.createBiquadFilter()); fxFlt2.type = 'allpass'; fxFlt2.frequency.value = 2400; fxFlt2.Q.value = 0.707;
  var fxShp = mkSt(ctx.createWaveShaper()); fxShp.oversample = 'none'; fxShp.curve = null;
  // Effector wet parallel feedback delay + LFO modulation (Flanger/Phaser/Delay/Reverb/Trans/Ring)
  var fxModGain = mkSt(ctx.createGain()); fxModGain.gain.value = 1;
  var fxDel = mkSt(ctx.createDelay(1.0)); fxDel.delayTime.value = 0.008;
  var fxDelFb = mkSt(ctx.createGain()); fxDelFb.gain.value = 0;
  var fxDelWet = mkSt(ctx.createGain()); fxDelWet.gain.value = 0;
  var fxDry = mkSt(ctx.createGain()); fxDry.gain.value = 1;
  var fxMerge = mkSt(ctx.createGain()); fxMerge.gain.value = 1;
  var fxLfo = ctx.createOscillator(); fxLfo.type = 'sine'; fxLfo.frequency.value = 2.0;
  var fxLfoDel = ctx.createGain(); fxLfoDel.gain.value = 0;
  var fxLfoFlt = ctx.createGain(); fxLfoFlt.gain.value = 0;
  var fxLfoAmp = ctx.createGain(); fxLfoAmp.gain.value = 0;
  fxLfo.connect(fxLfoDel); fxLfoDel.connect(fxDel.delayTime);
  fxLfo.connect(fxLfoFlt); fxLfoFlt.connect(fxFlt.frequency);
  fxLfo.connect(fxLfoAmp); fxLfoAmp.connect(fxModGain.gain);
  try{ fxLfo.start(); }catch(_){}

  var d2 = mkDel(); // Effector stereo micro-spread + BL-Precedence delay
  var m3 = mkMat(); // Panipulator 3 x Polarity x BL-Precedence tilt

  // Polyverse Wider 2.0 Real Mono-Compatible Crossover Widener (Low Bypass 20Hz..20kHz + 0..200% Width + Mono)
  var wIn = mkSt(ctx.createGain());
  var wLowLP = mkSt(ctx.createBiquadFilter()); wLowLP.type = 'lowpass'; wLowLP.frequency.value = 20; wLowLP.Q.value = 0.707;
  var wHighHP = mkSt(ctx.createBiquadFilter()); wHighHP.type = 'highpass'; wHighHP.frequency.value = 20; wHighHP.Q.value = 0.707;
  var wLowG = mkSt(ctx.createGain()); wLowG.gain.value = 0;
  var wDryG = mkSt(ctx.createGain()); wDryG.gain.value = 1;
  var wAp1 = mkSt(ctx.createBiquadFilter()); wAp1.type = 'allpass'; wAp1.frequency.value = 420; wAp1.Q.value = 0.9;
  var wAp2 = mkSt(ctx.createBiquadFilter()); wAp2.type = 'allpass'; wAp2.frequency.value = 1650; wAp2.Q.value = 1.1;
  var wSideDel = mkSt(ctx.createDelay(0.05)); wSideDel.delayTime.value = 0.0045;
  var wSideSp = ctx.createChannelSplitter(2), wSideMg = ctx.createChannelMerger(2);
  var wSideL = ctx.createGain(), wSideR = ctx.createGain();
  wSideL.gain.value = 0; wSideR.gain.value = 0;
  var wOut = mkMat(); // Mono check / final Wider output matrix
  var outG = mkSt(ctx.createGain()); outG.gain.value = 1;

  m1.out.connect(d1.inp);
  d1.out.connect(m2.inp);
  m2.out.connect(fxFlt);
  fxFlt.connect(fxFlt2);
  fxFlt2.connect(fxShp);
  fxShp.connect(fxModGain);
  fxModGain.connect(fxDry); fxDry.connect(fxMerge);
  fxModGain.connect(fxDel); fxDel.connect(fxDelFb); fxDelFb.connect(fxDel); fxDel.connect(fxDelWet); fxDelWet.connect(fxMerge);
  fxMerge.connect(d2.inp);
  d2.out.connect(m3.inp);
  m3.out.connect(wIn);
  wIn.connect(wDryG); wDryG.connect(wOut.inp);
  wIn.connect(wLowLP); wLowLP.connect(wLowG); wLowG.connect(wOut.inp);
  wIn.connect(wHighHP); wHighHP.connect(wAp1); wAp1.connect(wAp2); wAp2.connect(wSideDel);
  wSideDel.connect(wSideSp);
  wSideSp.connect(wSideL, 0); wSideSp.connect(wSideR, 1);
  wSideL.connect(wSideMg, 0, 0); wSideR.connect(wSideMg, 0, 1);
  wSideMg.connect(wOut.inp);
  wOut.out.connect(outG);

  var allNodes = [
    m1.inp,m1.sp,m1.mg,m1.gLL,m1.gRL,m1.gLR,m1.gRR,
    d1.sp,d1.mg,d1.dL,d1.dR,
    m2.inp,m2.sp,m2.mg,m2.gLL,m2.gRL,m2.gLR,m2.gRR,
    fxFlt,fxFlt2,fxShp,fxModGain,fxDel,fxDelFb,fxDelWet,fxDry,fxMerge,fxLfo,fxLfoDel,fxLfoFlt,fxLfoAmp,
    d2.sp,d2.mg,d2.dL,d2.dR,
    m3.inp,m3.sp,m3.mg,m3.gLL,m3.gRL,m3.gLR,m3.gRR,
    wIn,wLowLP,wHighHP,wLowG,wDryG,wAp1,wAp2,wSideDel,wSideSp,wSideMg,wSideL,wSideR,
    wOut.inp,wOut.sp,wOut.mg,wOut.gLL,wOut.gRL,wOut.gLR,wOut.gRR,
    outG
  ];
  return {
    input:m1.inp, output:outG, m1:m1, d1:d1, m2:m2,
    fxFlt:fxFlt, fxFlt2:fxFlt2, fxShp:fxShp, fxModGain:fxModGain,
    fxDel:fxDel, fxDelFb:fxDelFb, fxDelWet:fxDelWet, fxDry:fxDry,
    fxLfo:fxLfo, fxLfoDel:fxLfoDel, fxLfoFlt:fxLfoFlt, fxLfoAmp:fxLfoAmp,
    d2:d2, m3:m3,
    wLowLP:wLowLP, wHighHP:wHighHP, wLowG:wLowG, wDryG:wDryG,
    wSideDel:wSideDel, wSideL:wSideL, wSideR:wSideR, wOut:wOut,
    nodes:allNodes
  };
};

window.__landerApplyPanRack = function(rack, ctx){
  if(!rack || !ctx) return;
  var cfg = window.__landerParsePanCfg();
  var t0 = ctx.currentTime || 0;
  var mul = window.__landerMatMul2;
  var db2g = function(db){ return Math.pow(10, Math.max(-36, Math.min(24, Number(db)||0))/20); };
  var setMat = function(m, arr){
    var lim = function(v){ return Math.max(-16, Math.min(16, isFinite(v)?v:0)); };
    try{ m.gLL.gain.cancelScheduledValues(t0); m.gRL.gain.cancelScheduledValues(t0); m.gLR.gain.cancelScheduledValues(t0); m.gRR.gain.cancelScheduledValues(t0); }catch(_){}
    m.gLL.gain.value = lim(arr[0]);
    m.gRL.gain.value = lim(arr[1]);
    m.gLR.gain.value = lim(arr[2]);
    m.gRR.gain.value = lim(arr[3]);
  };
  var setDel = function(d, lSec, rSec){
    var cl = Math.max(0, Math.min(0.45, isFinite(lSec)?lSec:0));
    var cr = Math.max(0, Math.min(0.45, isFinite(rSec)?rSec:0));
    try{
      if(d.dL.delayTime.cancelScheduledValues){ d.dL.delayTime.cancelScheduledValues(t0); d.dR.delayTime.cancelScheduledValues(t0); }
      if(cl === 0){ d.dL.delayTime.value = 0; if(d.dL.delayTime.setValueAtTime) d.dL.delayTime.setValueAtTime(0, t0); }
      else if(d.dL.delayTime.setTargetAtTime){ d.dL.delayTime.setTargetAtTime(cl, t0, 0.006); }
      else { d.dL.delayTime.value = cl; }
      if(cr === 0){ d.dR.delayTime.value = 0; if(d.dR.delayTime.setValueAtTime) d.dR.delayTime.setValueAtTime(0, t0); }
      else if(d.dR.delayTime.setTargetAtTime){ d.dR.delayTime.setTargetAtTime(cr, t0, 0.006); }
      else { d.dR.delayTime.value = cr; }
    }catch(_){ d.dL.delayTime.value = cl; d.dR.delayTime.value = cr; }
  };

  // --- M1: VUMTdeluxe -> StereoEncoder (IEM SN3D) -> GFM Psypan (Width + ILD) ---
  var M1 = [1, 0, 0, 1];
  if(cfg.vumt && cfg.vumt.on){
    var v = cfg.vumt;
    var gL = db2g(v.trimL) * (v.polL ? -1 : 1);
    var gR = db2g(v.trimR) * (v.polR ? -1 : 1);
    var vm = [gL, 0, 0, gR];
    var mG = db2g(v.trimMid||0), sG = db2g(v.trimSide||0);
    if(Math.abs(v.trimMid||0) > 0.05 || Math.abs(v.trimSide||0) > 0.05){
      var ms = [0.5*(mG+sG), 0.5*(mG-sG), 0.5*(mG-sG), 0.5*(mG+sG)];
      vm = mul(ms, vm);
    }
    var mon = String(v.monitor||'stereo');
    if(mon === 'swap'){ vm = mul([0,1,1,0], vm); }
    else if(mon === 'left'){ vm = mul([1,0,1,0], vm); }
    else if(mon === 'right'){ vm = mul([0,1,0,1], vm); }
    else if(mon === 'mid' || mon === 'mono'){ vm = mul([0.5,0.5,0.5,0.5], vm); }
    else if(mon === 'side'){ vm = mul([0.5,-0.5,-0.5,0.5], vm); }
    M1 = mul(vm, M1);
  }
  if(cfg.stereoEnc && cfg.stereoEnc.on){
    var se = cfg.stereoEnc;
    var deg = Math.PI / 180;
    var az0 = (Number(se.az)||0) * deg;
    var el0 = (Number(se.el)||0) * deg;
    var rl0 = (Number(se.roll)||0) * deg;
    var hw  = ((Number(se.width)||0) * 0.5) * deg;
    var calcWY = function(sideSign){
      var aOff = sideSign * hw;
      var azS = az0 + aOff * Math.cos(rl0);
      var elS = Math.max(-Math.PI*0.499, Math.min(Math.PI*0.499, el0 + aOff * Math.sin(rl0)));
      var sn = se.sn3d !== false ? 1.0 : 1.7320508;
      var W = 0.70710678;
      var Y = Math.sin(azS) * Math.cos(elS) * sn;
      return [W, Y];
    };
    var sL = calcWY(1), sR = calcWY(-1);
    M1 = mul([sL[0], sR[0], sL[1], sR[1]], M1);
  }
  var d1L = 0, d1R = 0;
  if(cfg.psypan && cfg.psypan.on){
    var ps = cfg.psypan;
    var pVal = Math.max(0, Math.min(1, Number(ps.pan!==undefined?ps.pan:0.5)));
    var wVal = Math.max(0, Math.min(1, Number(ps.width!==undefined?ps.width:0.5)));
    var xItd = Math.max(0, Math.min(1, Number(ps.xitd!==undefined?ps.xitd:0.5)));
    var sideW = wVal * 1.35;
    var wMat = [0.5*(1+sideW), 0.5*(1-sideW), 0.5*(1-sideW), 0.5*(1+sideW)];
    var ang = pVal * Math.PI * 0.5;
    var pL = Math.cos(ang) * 1.32;
    var pR = Math.sin(ang) * 1.32;
    var xfeed = (1 - Math.abs(pVal - 0.5)*2) * 0.12;
    var pMat = [pL, xfeed*pL, xfeed*pR, pR];
    M1 = mul(mul(pMat, wMat), M1);
    var itdSec = Math.abs(pVal - 0.5) * 2.0 * xItd * 0.00072;
    if(pVal < 0.5){ d1R += itdSec; } else { d1L += itdSec; }
  }

  // --- D1 + M2: QuickHaas + ALL 12 Image-Line Effector Modes ---
  var M2 = [1, 0, 0, 1];
  if(cfg.quickHaas && cfg.quickHaas.on){
    var qh = cfg.quickHaas;
    var qMs = Math.max(-20, Math.min(20, Number(qh.ms)||0));
    var qSec = Math.abs(qMs) / 1000.0;
    var st = Number(qh.stereoType)||0;
    if(st === 1){ d1L += qSec; }
    else if(st === 2){ d1R += qSec; }
    else if(st === 3){
      if(qMs < 0){ d1R += qSec; } else { d1L += qSec; }
      M2 = mul([1.08, -0.22, -0.22, 1.08], M2);
    }else{
      if(qMs < 0){ d1R += qSec; } else if(qMs > 0){ d1L += qSec; }
    }
  }

  var d2L = 0, d2R = 0;
  var f1Type = 'allpass', f1Freq = 1200, f1Q = 0.707, f1Gain = 0;
  var f2Type = 'allpass', f2Freq = 2400, f2Q = 0.707, f2Gain = 0;
  var fxDist = 0, fxBit = 0;
  var delT = 0.008, delFb = 0, delWet = 0, dryG = 1, modBase = 1;
  var lfoHz = 2.0, lfoDel = 0, lfoFlt = 0, lfoAmp = 0;

  if(cfg.effector && cfg.effector.on && !cfg.effector.bypass){
    var ef = cfg.effector;
    var efMode = (ef.mode !== undefined) ? Number(ef.mode) : 7;
    var ex = Math.max(0, Math.min(1, Number(ef.x!==undefined?ef.x:0.5)));
    var ey = Math.max(0, Math.min(1, Number(ef.y!==undefined?ef.y:0.5)));
    var wet = Math.max(0, Math.min(1, Number(ef.mix!==undefined?ef.mix:1)));
    var tempoIdx = Math.max(0, Math.min(8, Number(ef.tempo!==undefined?ef.tempo:4)));
    // Tempo division rates (8/1, 4/1, 2/1, 1/1, 1/2, 1/4, 1/4T, 1/8, 1/8T @ 128 BPM)
    var tempoDivSec = [3.75, 1.875, 0.9375, 0.46875, 0.234375, 0.1171875, 0.078125, 0.05859375, 0.0390625];
    var beatSec = tempoDivSec[tempoIdx] || 0.234;

    if(efMode === 0){ // DISTORTION
      f1Type = 'lowpass'; f1Freq = 900 + ex * 11000; f1Q = 0.8 + ey * 2.5;
      fxDist = 1.5 + ey * 28.0 * wet;
    } else if(efMode === 1){ // LO-FI (crushed bandwidth + grit)
      f1Type = 'bandpass'; f1Freq = 350 + ex * 5200; f1Q = 0.9 + ey * 4.5;
      fxBit = 1 + ey * 10 * wet;
    } else if(efMode === 2){ // FLANGER
      delT = 0.002 + ex * 0.011; delFb = 0.15 + ey * 0.72; delWet = 0.75 * wet;
      lfoHz = Math.max(0.15, Math.min(8, 1 / Math.max(0.15, beatSec * 2)));
      lfoDel = 0.0012 + ey * 0.0045;
    } else if(efMode === 3){ // PHASER
      f1Type = 'allpass'; f1Freq = 260 + ex * 3400; f1Q = 1.5 + ey * 7.5;
      f2Type = 'notch'; f2Freq = 480 + ex * 4400; f2Q = 1.2 + ey * 6.5;
      lfoHz = Math.max(0.2, Math.min(10, 0.5 / Math.max(0.1, beatSec)));
      lfoFlt = (300 + ey * 1800) * wet;
    } else if(efMode === 4){ // FILTER
      f1Type = ex < 0.5 ? 'lowpass' : 'highpass';
      f1Freq = ex < 0.5 ? (160 * Math.pow(85, ex * 2)) : (90 * Math.pow(65, (ex - 0.5) * 2));
      f1Q = 0.7 + ey * 14.0;
    } else if(efMode === 5){ // DELAY
      delT = Math.min(0.95, Math.max(0.025, beatSec * (0.25 + ex * 1.5)));
      delFb = 0.12 + ey * 0.72; delWet = 0.85 * wet;
      f2Type = 'lowpass'; f2Freq = 1800 + ex * 8500;
    } else if(efMode === 6){ // REVERB (dense short multi-tap chamber)
      delT = 0.022 + ex * 0.055; delFb = 0.35 + ey * 0.52; delWet = 0.78 * wet;
      f2Type = 'lowshelf'; f2Freq = 450; f2Gain = -3 + ex * 6;
      d2L += 0.003 * wet; d2R += 0.007 * wet;
    } else if(efMode === 7){ // STEREO (exact skry.txt stereoizer)
      var sep = 0.25 + ey * 1.95;
      var tilt = (ex - 0.5) * 2.0;
      var balL = Math.max(0.35, 1.0 - Math.max(0, tilt) * 0.45);
      var balR = Math.max(0.35, 1.0 + Math.min(0, tilt) * 0.45);
      var efMat = [balL*0.5*(1+sep), balL*0.5*(1-sep), balR*0.5*(1-sep), balR*0.5*(1+sep)];
      M2 = mul([(1-wet)+wet*efMat[0], wet*efMat[1], wet*efMat[2], (1-wet)+wet*efMat[3]], M2);
      var efDelay = ey * 0.0014 * wet;
      if(tilt >= 0){ d2L += efDelay * (0.35 + 0.65*Math.abs(tilt)); }
      else { d2R += efDelay * (0.35 + 0.65*Math.abs(tilt)); }
    } else if(efMode === 8){ // TRANS (rhythmic trance-gate tremolo)
      lfoHz = Math.max(1, Math.min(24, 1 / Math.max(0.04, beatSec)));
      modBase = Math.max(0.25, 1.0 - ey * 0.5 * wet);
      lfoAmp = ey * 0.55 * wet;
      f1Type = 'highshelf'; f1Freq = 3500; f1Gain = (ex - 0.5) * 8;
    } else if(efMode === 9){ // GRAIN (granular micro-loop comb)
      delT = 0.009 + ex * 0.042; delFb = 0.28 + ey * 0.56; delWet = 0.85 * wet;
      lfoHz = 4 + ex * 16; lfoDel = 0.002 + ey * 0.007;
    } else if(efMode === 10){ // VOX (dual formant vocal resonator)
      f1Type = 'peaking'; f1Freq = 280 + ex * 780; f1Q = 3.2 + ey * 6.0; f1Gain = 10 * wet;
      f2Type = 'peaking'; f2Freq = 950 + ey * 2300; f2Q = 3.5 + ex * 5.0; f2Gain = 9 * wet;
    } else if(efMode === 11){ // RING (ring modulator amplitude carrier)
      lfoHz = 45 + ex * 920;
      modBase = 1.0 - wet * 0.65;
      lfoAmp = (0.35 + ey * 0.65) * wet;
    }
  }
  try{
    rack.fxFlt.type = f1Type; rack.fxFlt.frequency.value = f1Freq; rack.fxFlt.Q.value = f1Q; rack.fxFlt.gain.value = f1Gain;
    rack.fxFlt2.type = f2Type; rack.fxFlt2.frequency.value = f2Freq; rack.fxFlt2.Q.value = f2Q; rack.fxFlt2.gain.value = f2Gain;
    rack.fxDel.delayTime.value = delT; rack.fxDelFb.gain.value = delFb; rack.fxDelWet.gain.value = delWet; rack.fxDry.gain.value = dryG;
    rack.fxModGain.gain.value = modBase;
    rack.fxLfo.frequency.value = lfoHz; rack.fxLfoDel.gain.value = lfoDel; rack.fxLfoFlt.gain.value = lfoFlt; rack.fxLfoAmp.gain.value = lfoAmp;
    if(fxDist <= 0.01 && fxBit <= 0.01){
      rack.fxShp.curve = null;
    } else {
      var nS = 512, cv = new Float32Array(nS);
      for(var si = 0; si < nS; si++){
        var xS = (si * 2) / (nS - 1) - 1;
        if(fxBit > 0.01){
          var steps = Math.max(3, Math.round(32 - fxBit * 2.4));
          cv[si] = Math.round(xS * steps) / steps;
        } else {
          cv[si] = Math.tanh(xS * fxDist) / Math.tanh(fxDist);
        }
      }
      rack.fxShp.curve = cv;
    }
  }catch(_){}

  // --- D2 + M3: BL-Precedence + Panipulator 3 + Polarity ---
  var M3 = [1, 0, 0, 1];
  if(cfg.precedence && cfg.precedence.on){
    var prD = Math.max(-1, Math.min(1, Number(cfg.precedence.delay)||0));
    var prSec = Math.abs(prD) * 0.005;
    if(prD < 0){ d2R += prSec; M3 = mul([1.05, 0, 0, 0.94], M3); }
    else if(prD > 0){ d2L += prSec; M3 = mul([0.94, 0, 0, 1.05], M3); }
    else { M3 = mul([1.04, -0.06, -0.06, 1.04], M3); }
  }
  if(cfg.panipulator && cfg.panipulator.on){
    var pn = cfg.panipulator;
    var pL = pn.polL ? -1 : 1, pR = pn.polR ? -1 : 1;
    var pm = [pL, 0, 0, pR];
    if(pn.swap){ pm = mul([0,1,1,0], pm); }
    var pnMode = String(pn.mode || (pn.mono ? 'mono' : 'stereo'));
    if(pnMode === 'mono' || pn.mono){ pm = mul([0.5,0.5,0.5,0.5], pm); }
    else if(pnMode === 'left'){ pm = mul([1,0,1,0], pm); }
    else if(pnMode === 'right'){ pm = mul([0,1,0,1], pm); }
    else if(pnMode === 'diff'){ pm = mul([0.5,-0.5,-0.5,0.5], pm); }
    var og = db2g(pn.outGainDb||0);
    var mix = Math.max(0, Math.min(100, Number(pn.mix!==undefined?pn.mix:100))) / 100;
    M3 = mul([(1-mix) + mix*pm[0]*og, mix*pm[1]*og, mix*pm[2]*og, (1-mix) + mix*pm[3]*og], M3);
  }
  if(cfg.polarity && cfg.polarity.on){
    var polM = String(cfg.polarity.mode||'off').toLowerCase();
    if(polM === 'l'){ M3 = mul([-1,0,0,1], M3); }
    else if(polM === 'r'){ M3 = mul([1,0,0,-1], M3); }
    else if(polM === 'lr'){ M3 = mul([-1,0,0,-1], M3); }
  }

  // --- Polyverse Wider 2.0 Crossover Widener (0..200% + Low Bypass Hz + Mono Check + Power) ---
  var wAmt = (typeof P === 'object' && P) ? Math.max(0, Math.min(200, Number(P.micWider)||0)) : 0;
  var wLowHz = (typeof P === 'object' && P && P._widerLowHz) ? Math.max(20, Math.min(20000, Number(P._widerLowHz)||20)) : 20;
  var wMono = (typeof P === 'object' && P) ? Boolean(P._widerMono) : false;
  var wByp = (typeof P === 'object' && P) ? Boolean(P._widerBypass) : false;
  if(rack.wLowLP && rack.wHighHP && rack.wOut){
    var activeW = !wByp && wAmt > 0.5;
    if(activeW){
      var normW = wAmt / 100; // 0..2.0 (200% = full Wider 2.0 stretch)
      rack.wLowLP.frequency.value = wLowHz;
      rack.wHighHP.frequency.value = wLowHz;
      rack.wLowG.gain.value = wLowHz > 22 ? 0.25 : 0;
      rack.wDryG.gain.value = 1.0;
      var sAmt = Math.min(1.35, normW * 0.62);
      rack.wSideDel.delayTime.value = 0.0025 + normW * 0.0045;
      // Complementary +/- allpass side injection -> 100% mono-compatible (cancels cleanly on L+R sum!)
      rack.wSideL.gain.value = sAmt;
      rack.wSideR.gain.value = -sAmt;
    } else {
      rack.wLowG.gain.value = 0;
      rack.wDryG.gain.value = 1.0;
      rack.wSideL.gain.value = 0;
      rack.wSideR.gain.value = 0;
    }
    setMat(rack.wOut, (!wByp && wMono) ? [0.5, 0.5, 0.5, 0.5] : [1, 0, 0, 1]);
  }

  setMat(rack.m1, M1);
  setDel(rack.d1, d1L, d1R);
  setMat(rack.m2, M2);
  setDel(rack.d2, d2L, d2R);
  setMat(rack.m3, M3);
};

var C={
_outTrack:null,_swapActive:false,_lastMuteState:null,_mutePending:null,
mp3InputNode:null,isMp3Playing:false,_mp3Audio:null,_mp3SourceNode:null,_currentMp3Url:null,_pendingMp3Url:null,
mp3InputNode2:null,isMp3Playing2:false,_mp3Audio2:null,_mp3SourceNode2:null,_currentMp3Url2:null,_pendingMp3Url2:null,
engineCtx:null,_curves:null,micPitchNode:null,autoTuneNode:null,
micRecordStream:null,mediaRecorder:null,recordedChunks:[],isRecording:false,
micGateNode:null,micLevelAnalyser:null,micLevelMeterInterval:null,processedStream:null,
_muteInterval:null,_muteDebounce:null,finalGain:null,masterMakeup:null,micPostPan:null,
hardClipperNode:null,clipperMakeup:null,overMakeup:null,polarityNode:null,
_fadeInterval:null,_savedPreset2:null,_workletsLoaded:false,_workletStatus:{},
reverbBuffer:null,reverbBufferKey:null,lastDecay:null,_saveTimer:null,
_oppSilentFrames:0,_autoReapplyInterval:null,_iosPannerInterval:null,
_lastTrackKey:null,_visibilityHandler:null,_pageShowHandler:null,
_lastSampleRate:null,_force2chNode:null,_iosWatchStarted:false,_netPoll:null,
_nativeAudioReady:{1:false,2:false},_nativeAudioName:{1:'',2:''},
_mp3Dur:{1:0,2:0},_mp3Pos:{1:0,2:0},_mp3SeekPending:{1:0,2:0},
_mp3Anchor:{1:{pos:0,ctxT:0,valid:false},2:{pos:0,ctxT:0,valid:false}},
_nativePcmState:{
  1:{nextTime:0,nodes:[],pool:[],pulling:false,timer:null,gen:0},
  2:{nextTime:0,nodes:[],pool:[],pulling:false,timer:null,gen:0}
},
initCurves:function(){this._curves=this._curves||{overDist:this.makeDistortionCurve(P.clipHardness||200)};},
startB:function(){
if(!P.mp3Player2Enabled)return;
var hasNative2=Boolean(this._nativeAudioReady&&this._nativeAudioReady[2]);
if(!hasNative2&&(!this._mp3Audio2||!this._mp3Audio2.src))return;
if(this.engineCtx&&this.engineCtx.state!=='running')this.engineCtx.resume().catch(function(){});
this._swapActive=true;this.isMp3Playing2=true;
if(hasNative2){
  this._startNativeAudioPull(2);
}else if(this._mp3Audio2&&this._mp3Audio2.paused){
  try{this._mp3Audio2.currentTime=0;this._mp3Audio2.volume=1;var pr=this._mp3Audio2.play();if(pr&&pr.catch)pr.catch(function(){});}catch(e){}
}
var g=P.mp3Vol*Math.pow(10,P.mp3DbBoost/20);
if(this.mp3Nodes&&this.mp3Nodes.input)this.mp3Nodes.input.gain.value=0;
if(this.mp3InputNode2)this.mp3InputNode2.gain.value=g;
this.update();
},
handleMute:function(muted){
var mBool=Boolean(muted);
if(mBool===this._lastMuteState)return;
this._lastMuteState=mBool;P.micMuted=mBool;
if(mBool){
if(P.autoStopMp3OnMute&&this.isMp3Playing&&(Date.now()-(window.__yexRegSwitchAt||0)>1500)){
  if(this._mp3Audio)try{this._mp3Audio.pause();}catch(e){}
  if(typeof this._stopNativeAudioNodes==='function')this._stopNativeAudioNodes(1,true);
  try{if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull){window.webkit.messageHandlers.landerAudioPull.postMessage({op:'stop',slot:1});}}catch(_){}
  if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(e){}this._recSrc=null;}
  this.isMp3Playing=false;
  if(this.mp3Nodes&&this.mp3Nodes.input)this.mp3Nodes.input.gain.value=0;
  if(this.mp3InputNode)this.mp3InputNode.gain.value=0;
}
try{this._syncSelfMonitor();}catch(_){}
if(this._swapActive)return;
if(this._mutePending)clearTimeout(this._mutePending);
var self=this;
this._mutePending=setTimeout(function(){self._mutePending=null;if(P.micMuted&&!self._swapActive&&(Date.now()-(window.__yexRegSwitchAt||0)>1500)){self.startB();}},120);
this.update();
}else{
if(this._mutePending){clearTimeout(this._mutePending);this._mutePending=null;}
if(this._swapActive&&P.mp3Player2Enabled){
  try{this.stopMp32();}catch(_){}
}
this.update();
}
},
_isProtectedMasterNode:function(n){
  return !n||n===this._persistentMicSrc||n===this._masterDest||n===this._masterOutBus||n===this._masterSelfMonDC||n===this._masterSelfMonAntiAlias||n===this._masterSelfMonOpusCeil||n===this._masterSelfMonTxGate||n===this._masterSelfMonListenerCal||n===this._masterSelfMon||n===this._masterSelfMonFinalClamp||n===this._masterSelfMonDest||n===this._masterSelfMonFb||n===this._masterAnchor||n===this._masterProbe;
},
_acquireInputSource:function(ctx,stream){
  if(stream&&stream.__landerIsNativeMicStream&&typeof window.__landerCreateNativeMicNode==='function'){
    if(this._persistentMicSrc&&this._persistentMicCtx===ctx&&this._persistentMicStream===stream){
      try{this._persistentMicSrc.disconnect();}catch(_){}
      return this._persistentMicSrc;
    }
    var nSrc=window.__landerCreateNativeMicNode(ctx);
    if(nSrc){try{nSrc.mediaStream=stream;}catch(_){}}
    this._persistentMicSrc=nSrc;
    this._persistentMicCtx=ctx;
    this._persistentMicStream=stream;
    return nSrc;
  }
  if(this._persistentMicSrc&&this._persistentMicCtx===ctx&&this._persistentMicStream===stream){
    try{this._persistentMicSrc.disconnect();}catch(_){}
    return this._persistentMicSrc;
  }
  var mSrc=ctx.createMediaStreamSource(stream);
  this._persistentMicSrc=mSrc;
  this._persistentMicCtx=ctx;
  this._persistentMicStream=stream;
  return mSrc;
},
cleanupOldNodes:function(){if(this._micSignalWatchdog){clearInterval(this._micSignalWatchdog);this._micSignalWatchdog=null;}if(this._preMuteRawProbe){try{this._preMuteRawProbe.disconnect();}catch(_){}this._preMuteRawProbe=null;}
var _pA=this._mp3Audio,_pB=this._mp3Audio2;
var _oPA=_pA?_pA.pause:null,_oRA=_pA?_pA.remove:null;
var _oPB=_pB?_pB.pause:null,_oRB=_pB?_pB.remove:null;
if(_pA){_pA.pause=function(){};_pA.remove=function(){};}
if(_pB){_pB.pause=function(){};_pB.remove=function(){};}
if(this._muteInterval)clearInterval(this._muteInterval);
if(this._mutePending)clearTimeout(this._mutePending);
if(this._muteDebounce)clearTimeout(this._muteDebounce);
if(this.micLevelMeterInterval)clearInterval(this.micLevelMeterInterval);
if(this._fadeInterval)clearInterval(this._fadeInterval);
if(this._saveTimer)clearTimeout(this._saveTimer);
if(this._autoReapplyInterval)clearInterval(this._autoReapplyInterval);
if(this._iosPannerInterval)clearInterval(this._iosPannerInterval);
if(window.opponentAnalyzerTimer)clearTimeout(window.opponentAnalyzerTimer);
if(window.__yexPoll)clearInterval(window.__yexPoll);
if(window.YexOpponentNodes){var y=window.YexOpponentNodes;['source','splitter','analyserL','analyserR'].forEach(function(k){if(y[k]&&y[k].disconnect){try{y[k].disconnect();}catch(e){}}});window.YexOpponentNodes=null;}
var b=window.BienNodes;
if(b){
['source','micInHeadLfo','micLfoX','micLfoY','noiseSrc','micBaseX','micBaseY','inHeadBase'].forEach(function(k){if(b[k]&&b[k].stop){try{b[k].stop(0);}catch(e){}}});
Object.keys(b).forEach(function(k){
  var n=b[k];
  if(this._isProtectedMasterNode(n))return;
  if(n.disconnect){try{n.disconnect();}catch(e){}}
}.bind(this));
window.BienNodes=null;
}
if(Array.isArray(this._fastBusNodes)){
  this._fastBusNodes.forEach(function(n){
    if(this._isProtectedMasterNode(n))return;
    try{if(n.disconnect)n.disconnect();}catch(_){}
  }.bind(this));
  this._fastBusNodes=[];
}
if(this._panRack&&Array.isArray(this._panRack.nodes)){this._panRack.nodes.forEach(function(n){try{if(n&&n.disconnect)n.disconnect();}catch(_){}});this._panRack=null;}
if(this._fullReverb&&Array.isArray(this._fullReverb.nodes)){this._fullReverb.nodes.forEach(function(n){try{if(n&&n.disconnect)n.disconnect();}catch(_){}});this._fullReverb=null;}
[this.micPitchNode,this.autoTuneNode,this.hardClipperNode,this.micGateNode,this.discordInputVolGain].forEach(function(n){if(n){try{n.disconnect();}catch(e){}try{if(n.port&&n.port.close)n.port.close();}catch(e){}}});
// v10.12 PERSISTENT MASTER STREAM: NEVER kill _masterDest / processedStream during Fast-Bus <-> Full-DSP upgrades!
// Stopping the track mid-VC caused Discord WebRTC senders to drop effects while selfMonitor heard them!
if(window.__yex_killed&&this.processedStream){try{this.processedStream.getTracks().forEach(function(t){t.stop();});}catch(e){}}
this.reverbBuffer=null;
if(_pA){_pA.pause=_oPA;_pA.remove=_oRA;this._mp3Audio=_pA;if(!_pA.src&&this._currentMp3Url)_pA.src=this._currentMp3Url;}
if(_pB){_pB.pause=_oPB;_pB.remove=_oRB;this._mp3Audio2=_pB;if(!_pB.src&&this._currentMp3Url2)_pB.src=this._currentMp3Url2;}
},
saveParams:function(){
try{
var t={};
Object.keys(P).forEach(function(k){if(k==='micMutedManual')return;var v=P[k];if(typeof v==='number'||typeof v==='boolean'||typeof v==='string')t[k]=v;});
localStorage.setItem('yex_params_v1',JSON.stringify(t));
}catch(e){}
},
loadParams:function(){
try{
var r=localStorage.getItem('yex_params_v1');
if(!r)return;
var s=JSON.parse(r);
if(!s||typeof s!=='object'){throw new Error('bad');}
Object.keys(s).forEach(function(k){if(k==='micMutedManual')return;if(k in P)P[k]=s[k];});
P.micMutedManual=false;
if('micMutedManual' in s){try{delete s.micMutedManual;localStorage.setItem('yex_params_v1',JSON.stringify(s));}catch(_){}}
}catch(e){
try{localStorage.removeItem('yex_params_v1');if(typeof alert==='function'){setTimeout(function(){alert('YEX: params corruptos reseteados');},500);}}catch(_){}
}
/*keepManualPan*/
},
scheduleSave:function(){
if(this._saveTimer)clearTimeout(this._saveTimer);
var self=this;
this._saveTimer=setTimeout(function(){self.saveParams();},400);
},
resetParams:function(){
  resetPToDefaults();
  refreshHookDOMFromP();
  if(window.__landerHookUIMode==='stealth-ui'){
    try{
      if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.stealthHookBridge){
        window.webkit.messageHandlers.stealthHookBridge.postMessage({action:'resetParams'});
      }
    }catch(_){}
    return;
  }
  try{this.update();}catch(_){}
  try{if(typeof window.__yexReapply==='function')window.__yexReapply();}catch(_){}
},
createRouterMatrix:function(ctx){
var splitter=ctx.createChannelSplitter(2);
var merger=ctx.createChannelMerger(2);
var gLL=ctx.createGain(),gLR=ctx.createGain(),gRL=ctx.createGain(),gRR=ctx.createGain();
splitter.connect(gLL,0);splitter.connect(gLR,0);splitter.connect(gRL,1);splitter.connect(gRR,1);
gLL.connect(merger,0,0);gLR.connect(merger,0,1);gRL.connect(merger,0,0);gRR.connect(merger,0,1);
return {in:splitter,out:merger,gLL:gLL,gLR:gLR,gRL:gRL,gRR:gRR};
},
applyOutputRouting:function(mode,nodes){
if(window.__yexWiderMono)mode='Mono';
var ll=1,lr=0,rl=0,rr=1;
switch(mode){
case'Mono':ll=0.5;lr=0.5;rl=0.5;rr=0.5;break;
case'Dual L':ll=1;lr=1;rl=0;rr=0;break;
case'Dual R':ll=0;lr=0;rl=1;rr=1;break;
case'Solo L':ll=1;lr=0;rl=0;rr=0;break;
case'Solo R':ll=0;lr=0;rl=0;rr=1;break;
default:break;
}
nodes.gLL.gain.value=ll;nodes.gLR.gain.value=lr;nodes.gRL.gain.value=rl;nodes.gRR.gain.value=rr;
},
createStereoFX:function(ctx){
var splitter=ctx.createChannelSplitter(2);
var merger=ctx.createChannelMerger(2);
var sSum=ctx.createGain();
splitter.connect(sSum,0);splitter.connect(sSum,1);
var sDecorr=ctx.createDelay(0.06);sDecorr.delayTime.value=0.012;
sSum.connect(sDecorr);
var sSSum=ctx.createGain();sSSum.gain.value=0.5;
sDecorr.connect(sSSum);
var wL=ctx.createGain(),wR=ctx.createGain();
wL.gain.value=0;wR.gain.value=0;
sSSum.connect(wL);sSSum.connect(wR);
wL.connect(merger,0,0);wR.connect(merger,0,1);
var qhDryL=ctx.createGain(),qhDryR=ctx.createGain();
var qhWetL=ctx.createGain(),qhWetR=ctx.createGain();
var qhDelayL=ctx.createDelay(1),qhDelayR=ctx.createDelay(1);
qhDryL.gain.value=1;qhDryR.gain.value=1;
qhWetL.gain.value=0;qhWetR.gain.value=0;
splitter.connect(qhDryL,0);splitter.connect(qhDryR,1);
splitter.connect(qhDelayL,0);splitter.connect(qhDelayR,1);
qhDelayL.connect(qhWetL);qhDelayR.connect(qhWetR);
qhDryL.connect(merger,0,0);qhDryR.connect(merger,0,1);
qhWetL.connect(merger,0,0);qhWetR.connect(merger,0,1);
var oL=ctx.createDelay(1),ogL=ctx.createGain();
var oR=ctx.createDelay(1),ogR=ctx.createGain();
ogL.gain.value=0;ogR.gain.value=0;
splitter.connect(oL,0);oL.connect(ogL);ogL.connect(merger,0,1);
splitter.connect(oR,1);oR.connect(ogR);ogR.connect(merger,0,0);
return {in:splitter,out:merger,wideL:wL,wideR:wR,sDecorr:sDecorr,
qhDryL:qhDryL,qhDryR:qhDryR,qhWetL:qhWetL,qhWetR:qhWetR,
qhDelayL:qhDelayL,qhDelayR:qhDelayR,
oldHaasDelayL:oL,oldHaasGainL:ogL,oldHaasDelayR:oR,oldHaasGainR:ogR};
},
makeKrystalCurve:function(drive){
if(drive===undefined)drive=P.krystalWDrive;
drive=Math.max(0,Math.min(100,drive));
var n=1024,c=new Float32Array(n);
if(drive<0.5){for(var i=0;i<n;i++)c[i]=i*2/(n-1)-1;return c;}
var k=drive*0.12;
var norm=1/Math.tanh(k);
for(var j=0;j<n;j++){var x=j*2/(n-1)-1;c[j]=Math.tanh(x*k)*norm;}
return c;
},
makeHardClipCurve:function(){
if(this._hardClipCurve)return this._hardClipCurve;
var n=2049,c=new Float32Array(n);
for(var i=0;i<n;i++)c[i]=i*2/(n-1)-1;
this._hardClipCurve=c;return c;
},
makeX10OverdriveCurve:function(gain){
var n=2048,c=new Float32Array(n);
var g=Math.max(1.0,Math.min(10.0,Number(gain)||1.0));
var drive=Math.max(1.8,Math.min(14.0,g*1.25));
for(var i=0;i<n;i++){
  var x=(i*2)/(n-1)-1;
  if(g>3.0){var v=x*drive;c[i]=Math.max(-0.995,Math.min(0.995,v));}
  else{c[i]=Math.tanh(x*drive);}
}
return c;
},
loadWorklets:function(ctx){
var self=this;
if(this._workletsLoaded)return Promise.resolve();
if(!ctx.audioWorklet){this._workletsLoaded=true;return Promise.resolve();}
var tryAdd=function(fn,name){
try{
var src='('+fn.toString()+')();';
var blob=new Blob([src],{type:'application/javascript'});
var url=URL.createObjectURL(blob);
var dataUrl='data:application/javascript;base64,'+btoa(unescape(encodeURIComponent(src)));
return ctx.audioWorklet.addModule(url).then(function(){setTimeout(function(){try{URL.revokeObjectURL(url);}catch(_){}},5000);self._workletStatus[name]=true;return true;}).catch(function(){
try{URL.revokeObjectURL(url);}catch(_){}
return ctx.audioWorklet.addModule(dataUrl).then(function(){self._workletStatus[name]=true;return true;}).catch(function(e){self._workletStatus[name]=false;yexErr('worklet '+name,e);return false;});
});
}catch(e){self._workletStatus[name]=false;yexErr('worklet '+name,e);return Promise.resolve(false);}
};
var wlChain=Promise.all([tryAdd(WK_FORCE,'force-2ch'),tryAdd(WK_PITCH,'pitch'),tryAdd(WK_AT,'autotune'),tryAdd(WK_CLIP,'clipper'),tryAdd(WK_RN,'rnnoise'),tryAdd(WK_MAX,'stereo-max')]).then(function(){self._workletsLoaded=true;});
return Promise.race([wlChain,new Promise(function(resolve){setTimeout(function(){self._workletsLoaded=true;resolve();},2500);})]);
},
createNode:function(ctx,name){
try{return new AudioWorkletNode(ctx,name,{numberOfInputs:1,numberOfOutputs:1,outputChannelCount:[2],channelCount:2,channelCountMode:'explicit',channelInterpretation:'speakers'});}
catch(e){yexWarn('createNode fallback:',name,e);var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;}
},
createForce2CH:function(ctx){
try{return new AudioWorkletNode(ctx,'force-2ch',{numberOfInputs:1,numberOfOutputs:1,outputChannelCount:[2],channelCount:2,channelCountMode:'explicit',channelInterpretation:'speakers'});}
catch(e){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;}
},
applyIOSFix:function(){
var ctx=this.engineCtx;if(!ctx)return;var b=window.BienNodes;if(!b)return;if(!ctx.audioWorklet||!this._fullBuiltWithWorklets)return;
try{
if(b.micUpmix&&b.micRouter&&b.micRouter.in&&!b._forceMicUp){
var f1=this.createForce2CH(ctx);
try{if(f1.port)f1.port.postMessage({autoDetect:true});}catch(e){}
try{b.micUpmix.disconnect(b.micRouter.in);}catch(e){}
b.micUpmix.connect(f1);f1.connect(b.micRouter.in);b._forceMicUp=f1;
}
yexLog('applyIOSFix OK');
}catch(e){yexErr('applyIOSFix',e);}
},
startAutoReapply:function(){
var self=this;
if(this._autoReapplyInterval)clearInterval(this._autoReapplyInterval);
this._autoReapplyInterval=setInterval(function(){
try{
if(document.hidden||!window.__landerInVCFlag)return;
var b=window.BienNodes;if(!b||!b.dest)return;
var tr=b.dest.stream.getAudioTracks()[0];if(!tr)return;
var key=tr.id+'|'+tr.readyState+'|'+(self.engineCtx?self.engineCtx.state:'');
if(key!==self._lastTrackKey){self._lastTrackKey=key;self.applyIOSFix();}
}catch(e){}
},8000);
},
installVisibilityHandlers:function(){
var self=this;
this._visibilityHandler=function(){
if(document.visibilityState==='visible'){
try{if(self.engineCtx&&self.engineCtx.state!=='running')self.engineCtx.resume().catch(function(){});}catch(e){}
self.applyIOSFix();
}
};
this._pageShowHandler=function(){
try{if(self.engineCtx&&self.engineCtx.state!=='running')self.engineCtx.resume().catch(function(){});}catch(e){}
self.applyIOSFix();
};
document.addEventListener('visibilitychange',this._visibilityHandler);
window.addEventListener('pageshow',this._pageShowHandler);
},
_installEngineVcTxTracker:function(){
  if(window.__landerEngineVcTxHooked||window.__landerHookUIMode==='stealth-ui')return;
  window.__landerEngineVcTxHooked=true;
  if(typeof window.__yexInVoice==='undefined')window.__yexInVoice=false;
  if(typeof window.__yexSelfMuted==='undefined')window.__yexSelfMuted=false;
  if(typeof window.__yexSelfDeaf==='undefined')window.__yexSelfDeaf=false;
  if(typeof window.__yexDiscordSpeaking==='undefined')window.__yexDiscordSpeaking=false;
  if(typeof window.__yexSeenOp5==='undefined')window.__yexSeenOp5=false;
  var self=this;
  try{
    if(typeof WebSocket!=='undefined'&&WebSocket.prototype&&typeof WebSocket.prototype.send==='function'&&!WebSocket.prototype.__landerVcTxWrapped){
      WebSocket.prototype.__landerVcTxWrapped=true;
      var origSend=WebSocket.prototype.send;
      WebSocket.prototype.send=function(data){
        try{
          if(typeof data==='string'&&data.length>6&&data.charCodeAt(0)===123){
            var url=String(this&&this.url||'');
            if(data.indexOf('"op":4')!==-1||data.indexOf('"op": 4')!==-1){
              var p4=JSON.parse(data);
              if(p4&&p4.op===4&&p4.d&&typeof p4.d==='object'){
                var inVc=Boolean(p4.d.channel_id);
                window.__yexInVoice=inVc;
                if(typeof p4.d.self_mute==='boolean')window.__yexSelfMuted=p4.d.self_mute;
                if(typeof p4.d.self_deaf==='boolean')window.__yexSelfDeaf=p4.d.self_deaf;
                if(!inVc){window.__yexSeenOp5=false;window.__yexDiscordSpeaking=false;}
                self._syncSelfMonitor();
              }
            }else if((data.indexOf('"op":5')!==-1||data.indexOf('"op": 5')!==-1)&&(url.indexOf('discord.media')!==-1||url.indexOf('discord.gg')!==-1||data.indexOf('"speaking"')!==-1)){
              var p5=JSON.parse(data);
              if(p5&&p5.op===5&&p5.d&&typeof p5.d==='object'&&typeof p5.d.speaking!=='undefined'){
                var firstOp5=!window.__yexSeenOp5;
                window.__yexSeenOp5=true;
                window.__yexInVoice=true;
                var spk=Boolean((Number(p5.d.speaking)||0)&7);
                if(firstOp5||window.__yexDiscordSpeaking!==spk){
                  window.__yexDiscordSpeaking=spk;
                  window.__landerDiscordWebSpeaking=spk;
                  window.__landerDiscordWebSpeakingKnown=true;
                  if(typeof window.__landerSyncWebKitVadGate==='function'){try{window.__landerSyncWebKitVadGate();}catch(_){}}
                  self._syncSelfMonitor();
                }
              }
            }
          }
        }catch(_){}
        return origSend.apply(this,arguments);
      };
    }
  }catch(_){}
},
_isSelfMonitorTxOpen:function(){
  try{
    var p=P||{};
    var hasLivePc=false;
    if(typeof NET==='object'&&NET&&Array.isArray(NET.pcs)){
      for(var i=0;i<NET.pcs.length;i++){
        var pc=NET.pcs[i];
        if(pc&&!pc.__landerSelfLoopback&&pc.connectionState!=='closed'&&pc.signalingState!=='closed'){hasLivePc=true;break;}
      }
    }
    var inVc=Boolean(window.__yexInVoice||hasLivePc);
    var mp3Live=Boolean(this.isMp3Playing||this.isMp3Playing2);
    if(window.__landerHookMp3Playing!==mp3Live){window.__landerHookMp3Playing=mp3Live;if(typeof window.__landerSyncNativeAudioState==='function'){try{window.__landerSyncNativeAudioState();}catch(_){}}if(typeof window.__landerRefreshNativeTxTap==='function'){try{window.__landerRefreshNativeTxTap();}catch(_){}}}
    if(!inVc){
      // Outside VC: behave 1:1 like Discord "Probar mi micrófono"
      if(p.micMutedManual&&!mp3Live)return false;
      return true;
    }
    // Inside VC: exact 1:1 truth of what others in VC hear!
    if(window.__yexSelfMuted||window.__yexSelfDeaf)return false;
    if(p.micMuted&&!this._swapActive)return false;
    if(p.micMutedManual&&!mp3Live)return false;
    if(p.realMonTx!==false&&window.__yexSeenOp5&&!window.__yexDiscordSpeaking&&!mp3Live){
      return false;
    }
    return true;
  }catch(_){return true;}
},
_ensureMasterDest:function(ctx){
  if(window.__landerHookUIMode==='stealth-ui')return null;
  this._installEngineVcTxTracker();
  if(this._masterDest&&this._masterOutBus&&this._masterSelfMon&&this._masterCtx===ctx){
    var tr=this._masterDest.stream&&this._masterDest.stream.getAudioTracks&&this._masterDest.stream.getAudioTracks()[0];
    if(tr&&tr.readyState==='live'){
      try{this._syncSelfMonitor();}catch(_){}
      return {bus:this._masterOutBus,dest:this._masterDest,selfMon:this._masterSelfMon,anchor:this._masterAnchor,probe:this._masterProbe};
    }
  }
  var st2=function(n){try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;};
  var bus=st2(ctx.createGain());bus.gain.value=1.0;
  var dest=st2(ctx.createMediaStreamDestination());
  // v10.22 TRUE 1:1 LISTENER-PERSPECTIVE SELF-MONITOR:
  // 1) `selfMonOpusCeil`: exact linear hard-clamp [-0.992, +0.992] matching WebRTC Opus 0 dBFS TX ceiling
  //    (eliminates false +6..+18 dB Float32 loudness above what Opus can physically transmit!).
  // 2) `selfMonTxGate`: mirrors real Discord VC op:4/op:5 TX/mute/deaf state.
  // 3) `selfMonListenerCal`: calibrated to Discord's exact 100% remote listener playback level
  //    (0.50 = -6.0 dB midpoint of Discord's 0-200% per-user volume scale * Discord Output Volume)
  //    so you hear yourself at the EXACT same dB balance as your friend hears you (never louder than VC!).
  // 4) `selfMon`: user slider (1.0 = exact 100% listener perspective, 2.0 = 200% listener perspective).
  // v10.37 1:1 REAL LOUDTEST SELF-MONITOR (STRICTLY ON MONITOR TAP — ZERO LIMITER ON OUTBOUND TX `dest`!):
  // 1) selfMonDC: transparent 20 Hz DC blocker (zero treble loss, removes asymmetric saturation DC offset).
  // 2) selfMonOpusCeil: exact 1:1 linear WebRTC 0.0 dBFS hard-wall [-0.995, +0.995] (NO compressor, NO lowpass, NO tanh!)
  //    Matches WebKit WebRTC Float32->Int16 ceiling bit-for-bit so loudtest NEVER lies & CoreAudio DAC NEVER whistles.
  // 3) selfMonListenerCal: exact 1:1 volume match against Discord Web incoming VC rivals (1.0 * outVol * remoteBoost).
  // 4) selfMonFinalClamp: transparent [-0.995, +0.995] post-slider guard so even at selfMonitorVol=2.0, CoreAudio NEVER overloads.
  // v11.2 PRO — EXACT 1:1 MULTI-IDENTICAL SELF-MONITOR (ZERO PUMPING, ZERO CHOPPING, ZERO PITIDO):
  // - Rivals stay 100% native in WebKit/CoreAudio; your self-monitor runs independently into ctx.destination
  //   so CoreAudio sums You + Rivals identically to a 3rd-party multi in the VC (zero 20:1 compressor chopping!).
  // - Signal chain: bus -> selfMonDC (20Hz HPF) -> selfMonAntiAlias (18kHz LPF) -> selfMonOpusCeil (4096-pt,
  //   oversample='2x', 1:1 linear <=0.95, tight wall to 0.992 matching exact WebRTC 0 dBFS TX) -> selfMonTxGate
  //   (exact Discord op:4/op:5 gate) -> selfMonListenerCal (exact 1.0 * outVol * remScale) -> selfMon ->
  //   selfMonFinalClamp (±0.992, oversample='none') -> selfMonFb -> ctx.destination.
  var selfMonDC=st2(ctx.createBiquadFilter());
  selfMonDC.type='highpass';selfMonDC.frequency.value=20;selfMonDC.Q.value=0.707;
  var selfMonAntiAlias=st2(ctx.createBiquadFilter());
  selfMonAntiAlias.type='lowpass';selfMonAntiAlias.frequency.value=18000;selfMonAntiAlias.Q.value=0.707;
  var selfMonOpusCeil=st2(ctx.createWaveShaper());
  try{
    var ocLen=4096,ocCurve=new Float32Array(ocLen),ocKnee=0.95,ocCeil=0.992,ocHead=ocCeil-ocKnee;
    for(var oci=0;oci<ocLen;oci++){
      var ox=(oci*2)/(ocLen-1)-1,oax=Math.abs(ox);
      if(oax<=ocKnee){ocCurve[oci]=ox;}
      else{
        var oy=ocKnee+ocHead*Math.tanh((oax-ocKnee)/ocHead);
        ocCurve[oci]=ox<0?-Math.min(ocCeil,oy):Math.min(ocCeil,oy);
      }
    }
    selfMonOpusCeil.curve=ocCurve;
    selfMonOpusCeil.oversample='2x';
  }catch(_){}
  var selfMonTxGate=st2(ctx.createGain());selfMonTxGate.gain.value=this._isSelfMonitorTxOpen()?1.0:0.0;
  var initOutVol=(typeof window.__landerDiscordOutputVol==='number'&&isFinite(window.__landerDiscordOutputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordOutputVol)):1.0;
  var initRemScale=(typeof window.__landerRemoteVoiceBoostPct==='number'&&isFinite(window.__landerRemoteVoiceBoostPct))?Math.max(0.5,Math.min(2.0,window.__landerRemoteVoiceBoostPct/100.0)):1.0;
  var initRefScale=(P&&P.opusHeadroom18===true)?0.125:1.0;
  var selfMonListenerCal=st2(ctx.createGain());selfMonListenerCal.gain.value=initRefScale*initOutVol*initRemScale;
  var selfMon=st2(ctx.createGain());selfMon.gain.value=P.selfMonitor?Math.max(0,Math.min(2,Number(P.selfMonitorVol!==undefined?P.selfMonitorVol:1))):0;
  var selfMonFinalClamp=st2(ctx.createWaveShaper());
  try{
    var fcLen=2048,fcCurve=new Float32Array(fcLen),fcKnee=0.95,fcCeil=0.992,fcHead=fcCeil-fcKnee;
    for(var fci=0;fci<fcLen;fci++){
      var fx=(fci*2)/(fcLen-1)-1,fax=Math.abs(fx);
      if(fax<=fcKnee){fcCurve[fci]=fx;}
      else{
        var fy=fcKnee+fcHead*Math.tanh((fax-fcKnee)/fcHead);
        fcCurve[fci]=fx<0?-Math.min(fcCeil,fy):Math.min(fcCeil,fy);
      }
    }
    selfMonFinalClamp.curve=fcCurve;
    selfMonFinalClamp.oversample='none';
  }catch(_){}
  var selfMonDest=st2(ctx.createMediaStreamDestination());
  try{selfMonDest.__landerIgnoreTxSniff=true;}catch(_){}
  var selfMonFb=st2(ctx.createGain());selfMonFb.gain.value=P.selfMonitor?1:0;
  var anchor=ctx.createGain();anchor.gain.value=1e-8;
  var probe=ctx.createAnalyser();probe.fftSize=256;
  // v12.8 GREEN-RING VAD GUARD (STRICTLY on `dest`, NEVER on `bus` / Shakaz UDP tap!):
  // Discord Web's AudioInput VAD (`t[e] > n && t[e] < 0`) treats any FFT bin >= 0 dB as -Infinity (silent!),
  // so pushing +12..+30 dB Float32 into `dest` turned OFF your own green speaking ring in DC #1!
  // Clamping ONLY the `dest` mirror at ±0.88 (-1.1 dBFS) guarantees every FFT bin < 0 dB (green ring ALWAYS works
  // on both voice & MP3!) while `bus -> shakaz-f32-tap -> Rust libopus -> UDP` stays 100% UNCLIPPED up to +30.1 dBFS!
  var destVadGuard=st2(ctx.createWaveShaper());
  try{
    var vgLen=1024,vgCurve=new Float32Array(vgLen),vgCeil=0.88;
    for(var vgi=0;vgi<vgLen;vgi++){
      var vx=(vgi*2)/(vgLen-1)-1;
      vgCurve[vgi]=Math.max(-vgCeil,Math.min(vgCeil,vx));
    }
    destVadGuard.curve=vgCurve;
    destVadGuard.oversample='none';
  }catch(_){}
  try{dest.__landerIgnoreTxSniff=true;}catch(_){}
  window.__landerMasterTxBus={ctx:ctx,bus:bus,dest:dest,hookOwned:true};
  bus.connect(destVadGuard);
  destVadGuard.connect(dest);
  bus.connect(selfMonDC);
  selfMonDC.connect(selfMonAntiAlias);
  selfMonAntiAlias.connect(selfMonOpusCeil);
  selfMonOpusCeil.connect(selfMonTxGate);
  selfMonTxGate.connect(selfMonListenerCal);
  selfMonListenerCal.connect(selfMon);
  selfMon.connect(selfMonFinalClamp);
  selfMonFinalClamp.connect(selfMonFb);
  selfMonFb.connect(ctx.destination);
  this._masterSelfMonSharedBus=null;
  bus.connect(anchor);
  anchor.connect(ctx.destination);
  bus.connect(probe);
  // v12.8 SHAKAZ NATIVE ARM64 LIBOPUS FLOAT32 (>0 dBFS) 40ms-BATCHED UDP TX TAP (ZERO CHOPPING!)
  try{
    var _hasNativeOpus = !window.__landerHookUIMode && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.landerOpusTx;
    if(_hasNativeOpus){
      if(!window.__landerShakazTapStats){
        window.__landerShakazTapStats = { loaded: false, encoded: 0, peakF32: 0, peakDb: -80, lastErr: '' };
      }
      var _shSelf = this;
      var _attachShakaz = function(){
        if(_shSelf._shakazTapAttached || _shSelf._shakazTapLoading) return;
        _shSelf._shakazTapLoading = true;
        var _u8ToB64 = function(u8){
          var ch = '', i = 0, n = u8.length;
          for(; i < n; i += 3072){
            var sl = u8.subarray(i, Math.min(n, i + 3072));
            ch += String.fromCharCode.apply(null, sl);
          }
          return btoa(ch);
        };
        var _b64ToU8 = function(b64){
          var bin = atob(b64), len = bin.length, u8 = new Uint8Array(len);
          for(var j = 0; j < len; j++) u8[j] = bin.charCodeAt(j);
          return u8;
        };
        var inFlight = 0;
        var activeFrameDiv = 0;
        var nativeQuietStreak = 99;
        var batchBuf = new Float32Array(3840); // 2 x 20ms frames = 40ms per IPC (25 Hz, 2x less MainThread load!)
        var batchCount = 0;
        var h = window.webkit.messageHandlers.landerOpusTx;
        var initBr = Math.max(64000, Math.min(510000, Number(P && P.bitrate) || 510000));
        try{ h.postMessage({ op: 'init', bitrate: initBr }); }catch(_){}
        if(typeof window.__landerSetShakazOpusActive === 'function'){
          window.__landerSetShakazOpusActive(true);
        }
        var _flushBatch = function(f32Slice){
          if(!f32Slice || !f32Slice.length) return;
          if(inFlight >= 8) return;
          inFlight++;
          try{
            var curBr = Math.max(64000, Math.min(510000, Number(P && P.bitrate) || 510000));
            var bytes = new Uint8Array(f32Slice.buffer, f32Slice.byteOffset, f32Slice.byteLength);
            var b64 = _u8ToB64(bytes);
            var prom = h.postMessage({ op: 'encode', pcm: b64, gain: 1.0, bitrate: curBr, loopback: false });
            if(prom && typeof prom.then === 'function'){
              prom.then(function(res){
                inFlight = Math.max(0, inFlight - 1);
                if(res && res.ok){
                  window.__landerShakazTapStats.encoded++;
                  var rawDec = (typeof res.decPeakDb === 'number' && isFinite(res.decPeakDb))
                    ? res.decPeakDb
                    : ((typeof res.peakDb === 'number' && isFinite(res.peakDb)) ? res.peakDb : -80);
                  var nowMs = Date.now();
                  window.__landerShakazTapStats.decPeakDb = rawDec;
                  window.__landerShakazTapStats.lastDecAt = nowMs;
                  if(typeof window.__landerShakazTapStats.decHoldDb !== 'number' || rawDec >= window.__landerShakazTapStats.decHoldDb || (nowMs - (window.__landerShakazTapStats.decHoldAt || 0)) > 1400){
                    window.__landerShakazTapStats.decHoldDb = rawDec;
                    window.__landerShakazTapStats.decHoldAt = nowMs;
                  }
                  if(res.pkt && typeof window.__landerPushShakazOpusPacket === 'function'){
                    if(typeof window.__landerSetShakazOpusActive === 'function') window.__landerSetShakazOpusActive(true);
                    window.__landerPushShakazOpusPacket(_b64ToU8(res.pkt));
                  }
                }
              }).catch(function(){ inFlight = Math.max(0, inFlight - 1); });
            }else{
              inFlight = Math.max(0, inFlight - 1);
            }
          }catch(_){ inFlight = Math.max(0, inFlight - 1); }
        };
        var _handleF32Frame = function(f32){
          if(!f32 || f32.length !== 1920) return;
          // Compute true unclipped Float32 peak of EVERY 20ms stereo frame locally (zero IPC cost!)
          var pk = 0;
          for(var k = 0; k < 1920; k += 2){
            var aL = f32[k]; if(aL < 0) aL = -aL; if(aL > pk) pk = aL;
            var aR = f32[k + 1]; if(aR < 0) aR = -aR; if(aR > pk) pk = aR;
          }
          var inDb = pk > 0.00001 ? Math.max(-80, Math.min(30.1, 20 * Math.log10(pk))) : -80;
          window.__landerShakazTapStats.peakF32 = pk;
          window.__landerShakazTapStats.peakDb = inDb;
          window.__landerShakazTapStats.peakAt = Date.now();

          var isNativeTx = Boolean(window.__landerNativeVoiceStats && window.__landerNativeVoiceStats.ready);
          if(isNativeTx){
            // v12.9: Yield cleanly when DesktopIdentityScripts authoritative AudioWorklet tap (`v129_tx`) owns UDP TX
            if(window.__landerNativeV129TxTapActive === true){
              batchCount = 0;
              return;
            }
            // v12.8 40ms-BATCHED UNCLIPPED FLOAT32 TX -> 20.00ms Swift RTP Pacer (ZERO MP3/voice chopping!)
            if(window.__landerVoiceSelfMute){
              nativeQuietStreak = 99;
              batchCount = 0;
              return;
            }
            if(pk >= 0.0003){
              nativeQuietStreak = 0;
            }else{
              nativeQuietStreak++;
              // Send 28 trailing quiet frames (~560ms) so quiet song intros/pauses stay smooth before DTX silence tail
              if(nativeQuietStreak > 28){
                if(batchCount > 0){
                  var tailSlice = batchBuf.subarray(0, batchCount * 1920);
                  batchCount = 0;
                  _flushBatch(tailSlice);
                }
                return;
              }
            }
            batchBuf.set(f32, batchCount * 1920);
            batchCount++;
            if(batchCount >= 2){
              batchCount = 0;
              _flushBatch(batchBuf);
            }
            return;
          }else{
            batchCount = 0;
            // Fallback WebKit mode: ultra-lean ~3 Hz metering probe, 0 Hz while silent or hidden
            if(pk < 0.0005 || document.hidden){
              activeFrameDiv = 0;
              return;
            }
            activeFrameDiv++;
            if(activeFrameDiv > 1 && (activeFrameDiv % 16) !== 0) return;
            if(inFlight >= 1) return;
            if(!window.__landerShakazOpusInjector) return;
            _flushBatch(f32);
          }
        };

        var _attachScriptProcessorFallback = function(){
          try{
            if(typeof ctx.createScriptProcessor !== 'function') return false;
            var sp = ctx.createScriptProcessor(1024, 2, 2);
            var sr = ctx.sampleRate || 48000;
            var step = sr / 48000;
            var ph = 0, pL = 0, pR = 0, idx = 0;
            var acc = new Float32Array(1920);
            sp.onaudioprocess = function(ev){
              var inp = ev.inputBuffer, out = ev.outputBuffer;
              if(out){
                for(var c = 0; c < out.numberOfChannels; c++) out.getChannelData(c).fill(0);
              }
              if(!inp || !inp.numberOfChannels) return;
              var iL = inp.getChannelData(0);
              var iR = inp.numberOfChannels > 1 ? inp.getChannelData(1) : iL;
              var len = iL.length;
              if(Math.abs(sr - 48000) < 10){
                for(var k = 0; k < len; k++){
                  var l = iL[k]; if(l !== l) l = 0;
                  var r = iR[k]; if(r !== r) r = 0;
                  acc[idx++] = l; acc[idx++] = r;
                  if(idx >= 1920){ _handleF32Frame(new Float32Array(acc)); idx = 0; }
                }
              }else{
                while(ph < len){
                  var i0 = ph | 0, frac = ph - i0;
                  var aL = i0 === 0 ? pL : iL[i0 - 1], bL = iL[i0];
                  var aR = i0 === 0 ? pR : iR[i0 - 1], bR = iR[i0];
                  var sL = aL + (bL - aL) * frac, sR = aR + (bR - aR) * frac;
                  if(sL !== sL) sL = 0; if(sR !== sR) sR = 0;
                  acc[idx++] = sL; acc[idx++] = sR;
                  if(idx >= 1920){ _handleF32Frame(new Float32Array(acc)); idx = 0; }
                  ph += step;
                }
                ph -= len; pL = iL[len - 1] || 0; pR = iR[len - 1] || 0;
              }
            };
            bus.connect(sp);
            sp.connect(anchor);
            _shSelf._shakazTapNode = sp;
            _shSelf._shakazTapAttached = true;
            _shSelf._shakazTapLoading = false;
            window.__landerShakazTap50Hz = true;
            window.__landerShakazTapStats.loaded = true;
            window.__landerShakazTapStats.lastErr = '';
            return true;
          }catch(_){ return false; }
        };

        if(!ctx.audioWorklet){
          if(!_attachScriptProcessorFallback()){
            _shSelf._shakazTapLoading = false;
            _shSelf._shakazTapAttached = false;
          }
          return;
        }
        var _shSrc = '(' + WK_SHAKAZ_TAP.toString() + ')();';
        var _shBlobUrl = '';
        try{
          _shBlobUrl = URL.createObjectURL(new Blob([_shSrc], { type: 'application/javascript' }));
        }catch(_){}
        var _shDataUrl = 'data:application/javascript;base64,' + btoa(unescape(encodeURIComponent(_shSrc)));
        var _loadMod = _shBlobUrl
          ? ctx.audioWorklet.addModule(_shBlobUrl).catch(function(){
              return ctx.audioWorklet.addModule(_shDataUrl);
            })
          : ctx.audioWorklet.addModule(_shDataUrl);
        _loadMod.then(function(){
          if(_shBlobUrl){ try{ URL.revokeObjectURL(_shBlobUrl); }catch(_){} }
          try{
            var tap = new AudioWorkletNode(ctx, 'shakaz-f32-tap', {
              numberOfInputs: 1, numberOfOutputs: 1, outputChannelCount: [2],
              channelCount: 2, channelCountMode: 'explicit', channelInterpretation: 'speakers'
            });
            bus.connect(tap);
            tap.connect(anchor);
            _shSelf._shakazTapNode = tap;
            _shSelf._shakazTapAttached = true;
            _shSelf._shakazTapLoading = false;
            window.__landerShakazTap50Hz = true;
            window.__landerShakazTapStats.loaded = true;
            window.__landerShakazTapStats.lastErr = '';
            tap.port.onmessage = function(ev){ _handleF32Frame(ev && ev.data); };
            window.__landerSyncShakazTapPause = function(paused){
              try{ tap.port.postMessage({ active: !paused }); }catch(_){}
            };
            if(window.__landerNativeV129TxTapActive === true){
              try{ tap.port.postMessage({ active: false }); }catch(_){}
            }
          }catch(eTap){
            if(!_attachScriptProcessorFallback()){
              _shSelf._shakazTapLoading = false;
              _shSelf._shakazTapAttached = false;
              window.__landerShakazTapStats.lastErr = String(eTap && eTap.message || eTap || 'tap_err');
            }
          }
        }).catch(function(eMod){
          if(_shBlobUrl){ try{ URL.revokeObjectURL(_shBlobUrl); }catch(_){} }
          if(!_attachScriptProcessorFallback()){
            _shSelf._shakazTapLoading = false;
            _shSelf._shakazTapAttached = false;
            window.__landerShakazTapStats.lastErr = String(eMod && eMod.message || eMod || 'mod_err');
          }
        });
      };
      this._retryShakazTap = _attachShakaz;
      _attachShakaz();
    }
  }catch(_){}

  try{
    if(this._masterSelfMonAudio){
      try{this._masterSelfMonAudio.pause();this._masterSelfMonAudio.srcObject=null;this._masterSelfMonAudio.remove();}catch(_){}
      this._masterSelfMonAudio=null;
    }
  }catch(_){}

  this._masterCtx=ctx;
  this._masterOutBus=bus;
  this._masterDest=dest;
  this._masterSelfMonDC=selfMonDC;
  this._masterSelfMonAntiAlias=selfMonAntiAlias;
  this._masterSelfMonOpusCeil=selfMonOpusCeil;
  this._masterSelfMonTxGate=selfMonTxGate;
  this._masterSelfMonListenerCal=selfMonListenerCal;
  this._masterSelfMon=selfMon;
  this._masterSelfMonFinalClamp=selfMonFinalClamp;
  this._masterSelfMonDest=selfMonDest;
  this._masterSelfMonFb=selfMonFb;
  this._masterAnchor=anchor;
  this._masterProbe=probe;
  try{this._syncSelfMonitor();}catch(_){}
  return {bus:bus,dest:dest,selfMon:selfMon,anchor:anchor,probe:probe};
},
_playOpusLoopbackFrame:function(){
  // v10.36: Retired 50Hz Base64 AudioBufferSourceNode loopback (replaced by zero-latency anti-pitido WebAudio monitor chain)
},
_syncSelfMonitor:function(){
  try{
    // CRITICAL: NEVER touch AudioContext or call getUserMedia inside StealthHookWebView!
    if(window.__landerHookUIMode==='stealth-ui')return;
    this._installEngineVcTxTracker();
    var p=P||{};
    var on=Boolean(p.selfMonitor);
    var vol=on?Math.max(0,Math.min(2.0,Number(p.selfMonitorVol!==undefined?p.selfMonitorVol:1.0))):0;
    this._opusLoopbackLive=false;
    this._opusLoopNextTime=0;
    if(on&&!this._dspEngaged&&!this._upgradingDSP){
      if(this._rawStream){
        if(this._needsFullDSP())this._engageDSPFromRaw();
        else this._engageFastBusFromRaw();
      }else if(!window.__yexInVoice&&!this._selfMonAcquiring&&navigator.mediaDevices&&navigator.mediaDevices.getUserMedia){
        var selfSM=this;
        this._selfMonAcquiring=true;
        navigator.mediaDevices.getUserMedia({audio:true}).then(function(){
          selfSM._selfMonAcquiring=false;
          try{selfSM._syncSelfMonitor();}catch(_){}
        }).catch(function(){selfSM._selfMonAcquiring=false;});
      }
    }
    var ctx=this.engineCtx;
    if(on&&ctx&&ctx.state!=='running'&&ctx.state!=='closed'){
      ctx.resume().catch(function(){});
    }
    var t0=(ctx&&ctx.currentTime)||0;
    var txOpen=on?this._isSelfMonitorTxOpen():false;
    if(typeof window.__landerSetSelfMonitorActive==='function'){
      try{window.__landerSetSelfMonitorActive(Boolean(on&&txOpen));}catch(_){}
    }
    if(this._masterSelfMonTxGate&&this._masterSelfMonTxGate.gain){
      var gateVal=txOpen?1.0:0.0;
      try{
        this._masterSelfMonTxGate.gain.cancelScheduledValues(t0);
        this._masterSelfMonTxGate.gain.setTargetAtTime(gateVal,t0,gateVal>0?0.006:0.012);
      }catch(_){this._masterSelfMonTxGate.gain.value=gateVal;}
    }
    if(this._masterSelfMonListenerCal&&this._masterSelfMonListenerCal.gain){
      var outVol=(typeof window.__landerDiscordOutputVol==='number'&&isFinite(window.__landerDiscordOutputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordOutputVol)):1.0;
      var remScale=(typeof window.__landerRemoteVoiceBoostPct==='number'&&isFinite(window.__landerRemoteVoiceBoostPct))?Math.max(0.5,Math.min(2.0,window.__landerRemoteVoiceBoostPct/100.0)):1.0;
      var refScale=(p.opusHeadroom18===true)?0.125:1.0;
      // Exact 1:1 match against Discord Web incoming rival <audio> (NO 0.78 drop!)
      var calGain=refScale*outVol*remScale;
      try{
        this._masterSelfMonListenerCal.gain.cancelScheduledValues(t0);
        this._masterSelfMonListenerCal.gain.setTargetAtTime(calGain,t0,0.012);
      }catch(_){this._masterSelfMonListenerCal.gain.value=calGain;}
    }
    var gNode=this._masterSelfMon||this.selfMonitorGain;
    if(gNode&&gNode.gain){
      try{
        gNode.gain.cancelScheduledValues(t0);
        gNode.gain.setTargetAtTime(vol,t0,vol>0?0.010:0.015);
      }catch(_){gNode.gain.value=vol;}
    }
    var smA=this._masterSelfMonAudio;
    var fb=this._masterSelfMonFb;
    this._smPlayPending=false;
    if(smA&&!smA.paused){try{smA.pause();}catch(_){}}
    if(fb&&fb.gain){
      try{
        fb.gain.cancelScheduledValues(t0);
        fb.gain.setTargetAtTime(on?1:0,t0,0.008);
      }catch(_){fb.gain.value=on?1:0;}
    }
  }catch(_){}
},
_stopNativeAudioNodes:function(slot,notifyNative){
  var slots=(slot===1||slot===2)?[slot]:[1,2];
  var self=this;
  slots.forEach(function(s){
    var st=self._nativePcmState&&self._nativePcmState[s];
    if(!st)return;
    st.gen=(st.gen||0)+1;
    st.pulling=false;
    if(st.timer){clearTimeout(st.timer);st.timer=null;}
    st.nextTime=0;
    var list=st.nodes||[];
    st.nodes=[];
    for(var i=0;i<list.length;i++){
      try{list[i].onended=null;list[i].stop();}catch(_){}
      try{list[i].disconnect();list[i].buffer=null;}catch(_){}
    }
    if(Array.isArray(st.pool)){
      for(var p=0;p<st.pool.length;p++){st.pool[p].busyUntil=0;}
    }
    if(notifyNative){
      try{
        if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull){
          window.webkit.messageHandlers.landerAudioPull.postMessage({op:'stop',slot:s}).catch(function(){});
        }else if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.discordNative){
          window.webkit.messageHandlers.discordNative.postMessage({type:'nativeAudioStop',slot:s});
        }
      }catch(_){}
    }
  });
},
_acquireNativeAudioBuf:function(st,ctx,frames,sr,now){
  if(!Array.isArray(st.pool))st.pool=[];
  for(var i=0;i<st.pool.length;i++){
    var entry=st.pool[i];
    if(entry.ctx===ctx&&entry.frames===frames&&entry.sr===sr&&entry.busyUntil<=now){
      return entry;
    }
  }
  var buf=ctx.createBuffer(2,frames,sr);
  var fresh={ctx:ctx,frames:frames,sr:sr,buf:buf,busyUntil:0};
  if(st.pool.length<4){
    st.pool.push(fresh);
  }else{
    var oldest=0;
    for(var j=1;j<st.pool.length;j++){
      if(st.pool[j].busyUntil<st.pool[oldest].busyUntil)oldest=j;
    }
    st.pool[oldest]=fresh;
  }
  return fresh;
},
_startNativeAudioPull:function(slot){
  var s=(Number(slot)===2)?2:1;
  var st=this._nativePcmState[s]||(this._nativePcmState[s]={nextTime:0,nodes:[],pool:[],pulling:false,timer:null,gen:0});
  this._stopNativeAudioNodes(s,false);
  var gen=st.gen;
  var self=this;
  var pendingSec=(this._mp3SeekPending&&typeof this._mp3SeekPending[s]==='number'&&isFinite(this._mp3SeekPending[s])&&this._mp3SeekPending[s]>0.01)?this._mp3SeekPending[s]:0;
  if(this._mp3SeekPending)this._mp3SeekPending[s]=0;
  if(this._mp3Pos)this._mp3Pos[s]=pendingSec;
  if(this._mp3Anchor)this._mp3Anchor[s]={pos:pendingSec,ctxT:(this.engineCtx?this.engineCtx.currentTime:0),valid:true};
  try{
    if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull){
      var initMsg=pendingSec>0.01?{op:'seek',slot:s,seconds:pendingSec}:{op:'reset',slot:s};
      window.webkit.messageHandlers.landerAudioPull.postMessage(initMsg).then(function(){
        if(st.gen===gen)self._pumpNativeAudioSlot(s,gen);
      }).catch(function(){
        if(st.gen===gen)self._pumpNativeAudioSlot(s,gen);
      });
    }else if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.discordNative){
      window.webkit.messageHandlers.discordNative.postMessage({type:'nativeAudioStart',slot:s});
    }
  }catch(_){}
},
_pumpNativeAudioSlot:function(slot,gen){
  var s=(Number(slot)===2)?2:1;
  var st=this._nativePcmState[s];
  if(!st||st.gen!==gen||st.pulling)return;
  if(s===1&&!this.isMp3Playing)return;
  if(s===2&&!this.isMp3Playing2)return;
  var pullH=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull;
  if(!pullH||typeof pullH.postMessage!=='function')return;
  var ctx=this.engineCtx;
  if(!ctx||ctx.state==='closed')return;
  var now=ctx.currentTime||0;
  var lead=st.nextTime-now;
  // Backpressure: keep ~0.55s–1.05s buffered ahead (~2 pulls/sec, zero RAM/XPC pileup!)
  if(lead>0.55){
    var waitMs=Math.max(40,Math.min(350,Math.round((lead-0.45)*1000)));
    var selfW=this;
    if(st.timer)clearTimeout(st.timer);
    st.timer=setTimeout(function(){st.timer=null;selfW._pumpNativeAudioSlot(s,gen);},waitMs);
    return;
  }
  st.pulling=true;
  var self=this;
  Promise.resolve(pullH.postMessage({op:'pull',slot:s,loop:true})).then(function(res){
    st.pulling=false;
    if(st.gen!==gen)return;
    if(s===1&&!self.isMp3Playing)return;
    if(s===2&&!self.isMp3Playing2)return;
    if(res&&res.ok&&res.b64){
      self._pushNativeAudioPCM(s,res.b64,res.sr||48000,res.ch||2,res.pos,res.dur);
      if(!res.eof){
        self._pumpNativeAudioSlot(s,gen);
      }
    }else if(!res||!res.eof){
      if(st.timer)clearTimeout(st.timer);
      st.timer=setTimeout(function(){st.timer=null;self._pumpNativeAudioSlot(s,gen);},250);
    }
  }).catch(function(){
    st.pulling=false;
    if(st.gen!==gen)return;
    if(st.timer)clearTimeout(st.timer);
    st.timer=setTimeout(function(){st.timer=null;self._pumpNativeAudioSlot(s,gen);},300);
  });
},
_pushNativeAudioPCM:function(slot,b64,sampleRate,channels,chunkPos,trackDur){
  try{
    var s=(Number(slot)===2)?2:1;
    if(s===1&&!this.isMp3Playing)return;
    if(s===2&&!this.isMp3Playing2)return;
    var ctx=this.engineCtx;
    if(!ctx||ctx.state==='closed')return;
    if(ctx.state!=='running')ctx.resume().catch(function(){});
    var targetNode=(s===2)?this.mp3InputNode2:this.mp3InputNode;
    if(!targetNode)return;
    var bin=atob(b64);
    var byteLen=bin.length;
    var ch=(Number(channels)===1)?1:2;
    var sr=Math.max(8000,Math.min(96000,Number(sampleRate)||48000));
    var frames=Math.floor(byteLen/(2*ch));
    if(frames<=0)return;
    var st=this._nativePcmState[s]||(this._nativePcmState[s]={nextTime:0,nodes:[],pool:[],pulling:false,timer:null,gen:0});
    var now=ctx.currentTime||0;
    var poolEntry=this._acquireNativeAudioBuf(st,ctx,frames,sr,now);
    var buf=poolEntry.buf;
    var outL=buf.getChannelData(0);
    var outR=buf.getChannelData(1);
    var inv=1/32768;
    if(ch===2){
      var off=0;
      for(var i=0;i<frames;i++){
        var loL=bin.charCodeAt(off)&255,hiL=bin.charCodeAt(off+1)&255;
        var sL=(hiL<<8)|loL;if(sL&0x8000)sL-=0x10000;
        var loR=bin.charCodeAt(off+2)&255,hiR=bin.charCodeAt(off+3)&255;
        var sR=(hiR<<8)|loR;if(sR&0x8000)sR-=0x10000;
        outL[i]=sL*inv;
        outR[i]=sR*inv;
        off+=4;
      }
    }else{
      var off1=0;
      for(var j=0;j<frames;j++){
        var lo=bin.charCodeAt(off1)&255,hi=bin.charCodeAt(off1+1)&255;
        var sv=(hi<<8)|lo;if(sv&0x8000)sv-=0x10000;
        var fv=sv*inv;
        outL[j]=fv;outR[j]=fv;
        off1+=2;
      }
    }
    var src=ctx.createBufferSource();
    src.buffer=buf;
    src.connect(targetNode);
    if(st.nextTime<now+0.02||st.nextTime>now+1.8){
      st.nextTime=now+0.04;
    }
    var startAt=st.nextTime;
    st.nextTime=startAt+buf.duration;
    poolEntry.busyUntil=startAt+buf.duration+0.08;
    if(typeof trackDur==='number'&&isFinite(trackDur)&&trackDur>0){
      if(!this._mp3Dur)this._mp3Dur={1:0,2:0};
      this._mp3Dur[s]=trackDur;
    }
    if(typeof chunkPos==='number'&&isFinite(chunkPos)&&chunkPos>=0){
      if(!this._mp3Anchor)this._mp3Anchor={1:{pos:0,ctxT:0,valid:false},2:{pos:0,ctxT:0,valid:false}};
      this._mp3Anchor[s]={pos:chunkPos,ctxT:startAt,valid:true};
    }
    st.nodes.push(src);
    if(st.nodes.length>6){
      var old=st.nodes.shift();
      try{old.onended=null;old.disconnect();old.buffer=null;}catch(_){}
    }
    src.onended=function(){
      src.onended=null;
      try{src.disconnect();src.buffer=null;}catch(_){}
      var idx=st.nodes.indexOf(src);
      if(idx>=0)st.nodes.splice(idx,1);
    };
    src.start(startAt);
  }catch(_){}
},
getMp3Time:function(slot){
  var s=(Number(slot)===2)?2:1;
  var playing=(s===2)?Boolean(this.isMp3Playing2):Boolean(this.isMp3Playing);
  var hasNative=Boolean(this._nativeAudioReady&&this._nativeAudioReady[s]);
  if(hasNative){
    var dur=(this._mp3Dur&&typeof this._mp3Dur[s]==='number'&&isFinite(this._mp3Dur[s]))?this._mp3Dur[s]:0;
    var pos=(this._mp3Pos&&typeof this._mp3Pos[s]==='number'&&isFinite(this._mp3Pos[s]))?this._mp3Pos[s]:0;
    var anc=this._mp3Anchor&&this._mp3Anchor[s];
    if(playing&&anc&&anc.valid&&this.engineCtx&&this.engineCtx.state!=='closed'){
      var est=anc.pos+(this.engineCtx.currentTime-anc.ctxT);
      if(isFinite(est)){
        pos=Math.max(0,est);
        if(dur>0&&pos>dur)pos=pos%dur;
      }
      if(this._mp3Pos)this._mp3Pos[s]=pos;
    }else if(!playing&&this._mp3SeekPending&&this._mp3SeekPending[s]>0){
      pos=this._mp3SeekPending[s];
    }
    return {pos:Math.max(0,pos),dur:Math.max(0,dur),playing:playing};
  }
  var aud=(s===2)?this._mp3Audio2:this._mp3Audio;
  if(aud&&aud.src){
    var aDur=(typeof aud.duration==='number'&&isFinite(aud.duration)&&aud.duration>0)?aud.duration:0;
    var aPos=(typeof aud.currentTime==='number'&&isFinite(aud.currentTime)&&aud.currentTime>=0)?aud.currentTime:0;
    return {pos:aPos,dur:aDur,playing:playing};
  }
  return {pos:0,dur:0,playing:false};
},
seekMp3:function(slot,seconds){
  try{
    var s=(Number(slot)===2)?2:1;
    var target=Number(seconds);
    if(!isFinite(target)||target<0)target=0;
    var hasNative=Boolean(this._nativeAudioReady&&this._nativeAudioReady[s]);
    if(hasNative){
      var dur=(this._mp3Dur&&this._mp3Dur[s]>0)?this._mp3Dur[s]:0;
      if(dur>0.25)target=Math.min(Math.max(0,dur-0.15),target);
      if(!this._mp3Pos)this._mp3Pos={1:0,2:0};
      if(!this._mp3SeekPending)this._mp3SeekPending={1:0,2:0};
      if(!this._mp3Anchor)this._mp3Anchor={1:{pos:0,ctxT:0,valid:false},2:{pos:0,ctxT:0,valid:false}};
      this._mp3Pos[s]=target;
      this._mp3Anchor[s]={pos:target,ctxT:(this.engineCtx?this.engineCtx.currentTime:0),valid:true};
      var isPlaying=(s===2)?Boolean(this.isMp3Playing2):Boolean(this.isMp3Playing);
      if(!isPlaying){
        this._mp3SeekPending[s]=target;
        var pullH0=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull;
        if(pullH0&&typeof pullH0.postMessage==='function'){
          pullH0.postMessage({op:'seek',slot:s,seconds:target}).catch(function(){});
        }
        return true;
      }
      this._mp3SeekPending[s]=0;
      var st=this._nativePcmState[s]||(this._nativePcmState[s]={nextTime:0,nodes:[],pool:[],pulling:false,timer:null,gen:0});
      this._stopNativeAudioNodes(s,false);
      var gen=st.gen;
      var self=this;
      var pullH=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull;
      if(pullH&&typeof pullH.postMessage==='function'){
        Promise.resolve(pullH.postMessage({op:'seek',slot:s,seconds:target})).then(function(res){
          if(st.gen!==gen)return;
          if(res&&typeof res.pos==='number'&&isFinite(res.pos)){
            self._mp3Pos[s]=res.pos;
            self._mp3Anchor[s]={pos:res.pos,ctxT:(self.engineCtx?self.engineCtx.currentTime:0),valid:true};
          }
          if(res&&typeof res.dur==='number'&&isFinite(res.dur)&&res.dur>0){
            self._mp3Dur[s]=res.dur;
          }
          self._pumpNativeAudioSlot(s,gen);
        }).catch(function(){
          if(st.gen===gen)self._pumpNativeAudioSlot(s,gen);
        });
      }
      return true;
    }
    var aud=(s===2)?this._mp3Audio2:this._mp3Audio;
    if(aud&&aud.src){
      var d=(typeof aud.duration==='number'&&isFinite(aud.duration)&&aud.duration>0)?aud.duration:0;
      var clamped=d>0.1?Math.min(Math.max(0,d-0.1),target):target;
      try{aud.currentTime=clamped;}catch(_){}
      if(this._mp3Pos)this._mp3Pos[s]=clamped;
      return true;
    }
  }catch(_){}
  return false;
},
_ensureMp3Elements:function(ctx,mp3In,mp3In2){
  try{
    if(!this._mp3Audio){
      this._mp3Audio=new Audio();this._mp3Audio.__yexOwn=true;this._mp3Audio.playsInline=true;this._mp3Audio.setAttribute('playsinline','');this._mp3Audio.loop=true;this._mp3Audio.controls=false;this._mp3Audio.volume=1;
      if(document.body)document.body.appendChild(this._mp3Audio);
      this._mp3SourceNode=ctx.createMediaElementSource(this._mp3Audio);
      if(this._pendingMp3Url){this._mp3Audio.src=this._pendingMp3Url;this._pendingMp3Url=null;}
    }
    if(this._mp3SourceNode&&mp3In){
      try{this._mp3SourceNode.disconnect();}catch(_){}
      try{this._mp3SourceNode.connect(mp3In);}catch(_){}
    }
    if(!this._mp3Audio2){
      this._mp3Audio2=new Audio();this._mp3Audio2.__yexOwn=true;this._mp3Audio2.playsInline=true;this._mp3Audio2.setAttribute('playsinline','');this._mp3Audio2.loop=true;this._mp3Audio2.controls=false;this._mp3Audio2.volume=1;
      if(document.body)document.body.appendChild(this._mp3Audio2);
      this._mp3SourceNode2=ctx.createMediaElementSource(this._mp3Audio2);
      if(this._pendingMp3Url2){this._mp3Audio2.src=this._pendingMp3Url2;this._pendingMp3Url2=null;}
    }
    if(this._mp3SourceNode2&&mp3In2){
      try{this._mp3SourceNode2.disconnect();}catch(_){}
      try{this._mp3SourceNode2.connect(mp3In2);}catch(_){}
    }
  }catch(_){}
},
_needsAudioWorklets:function(){
  try{
    var p=P;if(!p)return false;
    if(Math.abs(p.micPitch||0)>0.05)return true;
    if((p.autotune||0)>0.01)return true;
    if((p.rrnoise||0)>0.01)return true;
    if(p.antiOvertalk||p.preset2Active||p.useMichSet)return true;
  }catch(_){}
  return false;
},
_needsFullDSP:function(){
  try{
    var p=P;if(!p)return false;
    // v10.29 ZERO-GLITCH FAST-BUS: Gain, LoudMax, Overdrive, SweetChain, Blazin, Yeti, Preset1,
    // 5-band EQ/EQ Pro, Output Routing, Pan X, In-Head Pan, Polyverse Wider 2.0, Stereo Reverb,
    // Voice x10, MP3 A/B, and Self-Monitor ALL run 100% live in-place on native C++ Fast-Bus
    // with ZERO graph teardown and ZERO ConvolverNode stalls!
    if(Math.abs(p.micPitch||0)>0.05)return true;
    if((p.autotune||0)>0.01)return true;
    if((p.rrnoise||0)>0.01)return true;
    if(p.antiOvertalk||p.studioFxOn||p.krystalEnabled)return true;
    if(p.preset2Active||p.useMichSet)return true;
    if(Math.abs(p.micPosY||0)>0.05||Math.abs(p.micPosZ||0)>0.05)return true;
    if(p.micAutoPan||p.micAutoInHead||p.micAutoDodge||p.micPanToOpponent)return true;
    if(p.micCombinePos||p.micCombineHaas||p.micCombineInHead||p.micCombineWider)return true;
    if(p.micHaas||p.micQuickHaas)return true;
    if(p._polMode&&p._polMode!=='off')return true;
    if(p._pnpJson&&p._pnpJson.length>2)return true;
  }catch(_){}
  return false;
},
_needsAnyProcessing:function(){
  try{
    if(window.__landerNativeVoiceEnabled===true)return true;
    if(this._needsFullDSP())return true;
    if(this.isMp3Playing||this.isMp3Playing2||this.isRecording)return true;
    var xCfg=window.__landerVoiceX10Config||{};
    if(xCfg.enabled&&(Number(xCfg.gain||1)>1.02||xCfg.overdrive))return true;
    var p=P;if(!p)return false;
    if(p.micMutedManual||p.selfMonitor||p.micReverb||p.loudMax||p.useOverMode||p.useSweetChain||p.useBlazin||p.micYetiClassic||p.preset1Active)return true;
    if(Math.abs(Number(p.gain)||0)>0.25)return true;
    if(p.outputRouting&&p.outputRouting!=='Stereo'&&p.outputRouting!=='Mono')return true;
    if(Math.abs(Number(p.micPosX)||0)>0.1||Math.abs(Number(p.micInHeadPan)||0)>0.02)return true;
    if(!p._widerBypass&&((Number(p.micWider)||0)>0||p._widerMono))return true;
    if((p._panPresetId&&p._panPresetId!=='off')||(p._panRackJson&&p._panRackJson.indexOf('"on":true')>=0))return true;
    if(Math.abs(Number(p.bassGain)||0)>0.15||Math.abs(Number(p.trebleGain)||0)>0.15||Math.abs(Number(p.eqBody)||0)>0.15||Math.abs(Number(p.eqMud)||0)>0.15||Math.abs(Number(p.eqPresence)||0)>0.15||Math.abs(Number(p.eqBite)||0)>0.15)return true;
    if(p.eqProOn&&(Math.abs(Number(p.eqProSub)||0)>0.15||Math.abs(Number(p.eqProBody)||0)>0.15||Math.abs(Number(p.eqProMud)||0)>0.15||Math.abs(Number(p.eqProMid)||0)>0.15||Math.abs(Number(p.eqProPres)||0)>0.15||Math.abs(Number(p.eqProDeEss)||0)>0.15||Math.abs(Number(p.eqProAir)||0)>0.15||(p.eqProHP&&Math.abs(Number(p.eqProHP)-75)>2)))return true;
  }catch(_){}
  return false;
},
_createFastReverb:function(ctx){
  // v11.2 CLEAN STUDIO SCHROEDER/FREEVERB (0% SELF-CLIPPING AT 0 dB, SATURATES ONLY WHEN YOU PUSH dB/DRIVE!):
  // 4 prime damped comb lines/ch + 2 cascaded allpass diffusers + feedback-compensated sqrt(1 - fb^2) tap scaling.
  var st2=function(n){try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;};
  var input=st2(ctx.createGain());input.gain.value=1.0;
  var output=st2(ctx.createGain());output.gain.value=1.0;
  var dry=st2(ctx.createGain());dry.gain.value=1.0;
  var wet=st2(ctx.createGain());wet.gain.value=0.0;
  input.connect(dry);dry.connect(output);

  var preDelay=st2(ctx.createDelay(0.12));preDelay.delayTime.value=0.016;
  var hp=st2(ctx.createBiquadFilter());hp.type='highpass';hp.frequency.value=220;hp.Q.value=0.707;
  var ap1=st2(ctx.createBiquadFilter());ap1.type='allpass';ap1.frequency.value=1150;ap1.Q.value=0.707;
  var ap2=st2(ctx.createBiquadFilter());ap2.type='allpass';ap2.frequency.value=2750;ap2.Q.value=0.707;
  var damp=st2(ctx.createBiquadFilter());damp.type='lowpass';damp.frequency.value=5400;damp.Q.value=0.707;
  var wetSend=st2(ctx.createGain());wetSend.gain.value=0.0;
  input.connect(wetSend);wetSend.connect(hp);hp.connect(preDelay);

  var timesL=[0.0297,0.0371,0.0411,0.0437];
  var timesR=[0.0313,0.0389,0.0427,0.0461];
  var merger=ctx.createChannelMerger(2);
  var fbGains=[];
  var outTaps=[];
  var nodes=[input,output,dry,wet,preDelay,hp,ap1,ap2,damp,wetSend,merger];
  for(var i=0;i<4;i++){
    var signL=(i%2===0?1:-1);
    var dL=ctx.createDelay(0.2);dL.delayTime.value=timesL[i];
    var fL=ctx.createGain();fL.gain.value=0.0;
    var lpL=ctx.createBiquadFilter();lpL.type='lowpass';lpL.frequency.value=5200-i*480;
    var gL=ctx.createGain();gL.gain.value=signL*0.18;
    preDelay.connect(dL);dL.connect(lpL);lpL.connect(fL);fL.connect(dL);lpL.connect(gL);gL.connect(merger,0,0);

    var signR=(i%2===0?-1:1);
    var dR=ctx.createDelay(0.2);dR.delayTime.value=timesR[i];
    var fR=ctx.createGain();fR.gain.value=0.0;
    var lpR=ctx.createBiquadFilter();lpR.type='lowpass';lpR.frequency.value=5000-i*450;
    var gR=ctx.createGain();gR.gain.value=signR*0.18;
    preDelay.connect(dR);dR.connect(lpR);lpR.connect(fR);fR.connect(dR);lpR.connect(gR);gR.connect(merger,0,1);

    fbGains.push(fL,fR);
    outTaps.push({g:gL,s:signL},{g:gR,s:signR});
    nodes.push(dL,fL,lpL,gL,dR,fR,lpR,gR);
  }
  merger.connect(ap1);ap1.connect(ap2);ap2.connect(damp);damp.connect(wet);wet.connect(output);
  return {in:input,out:output,dry:dry,wet:wet,wetSend:wetSend,fbGains:fbGains,outTaps:outTaps,damp:damp,nodes:nodes};
},
_applyFastReverb:function(rvb,ctx,p){
  if(!rvb||!ctx)return;
  var t0=ctx.currentTime||0;
  var on=Boolean(p&&p.micReverb);
  if(on){
    var dc=Math.max(0.2,Math.min(4.0,Number(p.micReverbDecay!==undefined?p.micReverbDecay:1.1)||1.1));
    var vol=Math.max(0,Math.min(5,Number(p.micReverbVol!==undefined?p.micReverbVol:0.75)));
    // Exact RMS feedback energy compensation: prevents comb resonance peaks from EVER clipping at 0 dB!
    var fb=Math.min(0.78,0.26+dc*0.125);
    var normTap=0.22*Math.sqrt(Math.max(0.16,1.0-fb*fb));
    var wetG=Math.min(0.95,vol*0.36);
    var dryG=Math.max(0.84,1.0-vol*0.05);
    try{rvb.wetSend.gain.cancelScheduledValues(t0);rvb.wetSend.gain.setTargetAtTime(1.0,t0,0.015);}catch(_){rvb.wetSend.gain.value=1.0;}
    try{rvb.dry.gain.cancelScheduledValues(t0);rvb.dry.gain.setTargetAtTime(dryG,t0,0.015);}catch(_){rvb.dry.gain.value=dryG;}
    try{rvb.wet.gain.cancelScheduledValues(t0);rvb.wet.gain.setTargetAtTime(wetG,t0,0.02);}catch(_){rvb.wet.gain.value=wetG;}
    for(var i=0;i<rvb.fbGains.length;i++){
      try{rvb.fbGains[i].gain.cancelScheduledValues(t0);rvb.fbGains[i].gain.setTargetAtTime(fb,t0,0.025);}catch(_){rvb.fbGains[i].gain.value=fb;}
    }
    if(Array.isArray(rvb.outTaps)){
      for(var k=0;k<rvb.outTaps.length;k++){
        var tv=rvb.outTaps[k].s*normTap;
        try{rvb.outTaps[k].g.gain.cancelScheduledValues(t0);rvb.outTaps[k].g.gain.setTargetAtTime(tv,t0,0.02);}catch(_){rvb.outTaps[k].g.gain.value=tv;}
      }
    }
  }else{
    try{rvb.wetSend.gain.cancelScheduledValues(t0);rvb.wetSend.gain.setTargetAtTime(0.0,t0,0.012);}catch(_){rvb.wetSend.gain.value=0.0;}
    try{rvb.wet.gain.cancelScheduledValues(t0);rvb.wet.gain.setTargetAtTime(0.0,t0,0.015);}catch(_){rvb.wet.gain.value=0.0;}
    try{rvb.dry.gain.cancelScheduledValues(t0);rvb.dry.gain.setTargetAtTime(1.0,t0,0.012);}catch(_){rvb.dry.gain.value=1.0;}
    for(var j=0;j<rvb.fbGains.length;j++){
      try{rvb.fbGains[j].gain.cancelScheduledValues(t0);rvb.fbGains[j].gain.setTargetAtTime(0.0,t0,0.02);}catch(_){rvb.fbGains[j].gain.value=0.0;}
    }
  }
},
_dspEngaged:false,
_swapActiveSendersTrack:function(nt){
  if(!nt)return;
  try{nt.enabled=true;}catch(_){}
  var pcs=[];
  if(typeof NET==='object'&&NET&&Array.isArray(NET.pcs)){
    NET.pcs.forEach(function(p){if(p&&!p.__landerSelfLoopback&&pcs.indexOf(p)===-1)pcs.push(p);});
  }
  if(window.__landerAllPCs&&typeof window.__landerAllPCs.forEach==='function'){
    window.__landerAllPCs.forEach(function(p){if(p&&!p.__landerSelfLoopback&&pcs.indexOf(p)===-1)pcs.push(p);});
  }
  pcs.forEach(function(pc){
    try{
      if(!pc||pc.__landerSelfLoopback||pc.connectionState==='closed'||pc.signalingState==='closed')return;
      var swapped=new Set();
      if(typeof pc.getSenders==='function'){
        pc.getSenders().forEach(function(s){
          if(s&&s.track&&s.track.kind==='audio'&&s.track!==nt&&typeof s.replaceTrack==='function'){
            if(!s.track.__yexHooked&&s.track!==(window.BienNodes&&window.BienNodes.dest&&window.BienNodes.dest.stream&&window.BienNodes.dest.stream.getAudioTracks&&window.BienNodes.dest.stream.getAudioTracks()[0])){
              s.__yexDiscordOrigTrack=s.track;
              pc.__yexDiscordOrigTrack=s.track;
            }
            swapped.add(s);
            var fn=window.__yexOrigRT||s.replaceTrack;
            fn.call(s,nt).catch(function(){});
          }
        });
      }
      if(typeof pc.getTransceivers==='function'){
        pc.getTransceivers().forEach(function(t){
          try{
            var s=t&&t.sender;
            if(!s||swapped.has(s)||s.track===nt||typeof s.replaceTrack!=='function')return;
            var isAud=(s.track&&s.track.kind==='audio')||(t.receiver&&t.receiver.track&&t.receiver.track.kind==='audio');
            if(isAud&&t.direction!=='recvonly'&&t.direction!=='inactive'){
              swapped.add(s);
              var fn=window.__yexOrigRT||s.replaceTrack;
              fn.call(s,nt).catch(function(){});
            }
          }catch(_){}
        });
      }
    }catch(_){}
  });
},
_makeX10Curve:function(overdrive,drive){
  var n=1024,c=new Float32Array(n);
  var d=Math.max(1.2,Math.min(16.0,Number(drive)||2.0));
  for(var i=0;i<n;i++){
    var x=(i*2)/(n-1)-1;
    if(overdrive){
      var v=x*d;
      c[i]=Math.max(-0.995,Math.min(0.995,v));
    }else{
      c[i]=Math.tanh(x*d);
    }
  }
  return c;
},
_startRawMicZeroWatchdog:function(ctx,srcNode){
  var self=this;
  if(this._micSignalWatchdog){clearInterval(this._micSignalWatchdog);this._micSignalWatchdog=null;}
  if(this._preMuteRawProbe){try{this._preMuteRawProbe.disconnect();}catch(_){}this._preMuteRawProbe=null;}
  try{
    var probe=ctx.createAnalyser();
    probe.fftSize=256;
    srcNode.connect(probe);
    this._preMuteRawProbe=probe;
    this._rawZeroTicks=0;
    this._rawZeroBuf=new Float32Array(256);
    this._micSignalWatchdog=setInterval(function(){
      try{
        if(document.hidden||!window.__landerInVCFlag||!self._dspEngaged||!self._preMuteRawProbe)return;
        if(window.__landerNativeVoiceEnabled===true)return;
        var raw=self._rawStream;
        if(!raw||raw.__landerIsNativeMicStream)return;
        var rt=raw.getAudioTracks&&raw.getAudioTracks()[0];
        if(!rt||rt.readyState!=='live'||rt.enabled===false)return;
        if(window.__landerVoiceSelfMute||window.__landerDiscordSelfMuted||window.__yexSelfMuted)return;
        var buf=self._rawZeroBuf;
        if(!buf||buf.length!==self._preMuteRawProbe.fftSize){
          buf=new Float32Array(self._preMuteRawProbe.fftSize);
          self._rawZeroBuf=buf;
        }
        self._preMuteRawProbe.getFloatTimeDomainData(buf);
        var pk=0;
        for(var i=0;i<buf.length;i++){
          var a=Math.abs(buf[i]);
          if(a>pk)pk=a;
        }
        if(pk>0){
          self._rawZeroTicks=0;
        }else{
          self._rawZeroTicks=(self._rawZeroTicks||0)+1;
          if(self._rawZeroTicks>=5){
            self._rawZeroTicks=0;
            if(typeof window.__landerHealDeadHardwareMic==='function'){
              window.__landerHealDeadHardwareMic('hook-pre-mute-bit-exact-zero');
            }
          }
        }
      }catch(_){}
    },500);
  }catch(_){}
},
_applyX10ToFastBus:function(){
  try{
    if(!this._isFastBus||!this.engineCtx)return;
    var ctx=this.engineCtx,t0=ctx.currentTime||0,p=P||{};
    var cfg=window.__landerVoiceX10Config||{};
    var x10On=Boolean(cfg.enabled);
    var x10g=x10On?Math.max(1.0,Math.min(10.0,Number(cfg.gain)||1.0)):1.0;
    var x10Od=Boolean(x10On&&cfg.overdrive);

    var hookDb=isFinite(p.gain)?Math.max(-40,Math.min(60,Number(p.gain))):0;
    var hookLin=Math.pow(10,hookDb/20);
    var modeBoost=1.0;
    if(p.loudMax){modeBoost*=Math.pow(10,Math.max(0,Math.min(48,Number(p.loudDrive)||24))/20);}
    if(p.useOverMode){modeBoost*=Math.max(1.5,Math.min(12.0,(Number(p.micDrive)||20)*0.15));}
    else if(p.useSweetChain){modeBoost*=4.5;}
    else if(p.useBlazin){modeBoost*=Math.pow(10,12/20);}

    var mp3Live=Boolean(this.isMp3Playing||this.isMp3Playing2);
    var muteMic=Boolean(p.micMutedManual)||(Boolean(p.muteMicOnMp3)&&mp3Live);
    var allMuted=Boolean(muteMic&&!mp3Live);
    var xEff=x10Od?Math.min(24.0,x10g*1.8):x10g;
    var totalGain=Math.min(48.0,xEff*hookLin*modeBoost);

    try{
      var mp3Changed = (window.__landerHookMp3Playing !== mp3Live);
      window.__landerHookMp3Playing = mp3Live;
      var micMuteChanged = (window.__landerHookMicHardMuted !== muteMic);
      var allMuteChanged = (window.__landerHookAllMuted !== allMuted);
      window.__landerHookAllMuted = allMuted;
      if((micMuteChanged || mp3Changed) && typeof window.__landerSetHookMicHardMuted === 'function'){
        window.__landerSetHookMicHardMuted(muteMic);
      }
      if((allMuteChanged || micMuteChanged || mp3Changed) && typeof window.__landerSyncNativeAudioState === 'function'){
        window.__landerSyncNativeAudioState();
      }
    }catch(_){}

    if(this._fbMicMuteGain){
      try{this._fbMicMuteGain.gain.cancelScheduledValues(t0);}catch(_){}
      if(muteMic){
        try{this._fbMicMuteGain.gain.setValueAtTime(0.0,t0);}catch(_){}
        this._fbMicMuteGain.gain.value=0.0;
      }else{
        this._fbMicMuteGain.gain.setTargetAtTime(1.0,t0,0.008);
      }
    }
    if(this.x10FastGain){
      try{this.x10FastGain.gain.cancelScheduledValues(t0);}catch(_){}
      this.x10FastGain.gain.setTargetAtTime(totalGain,t0,0.012);
    }

    var eqPro=Boolean(p.eqProOn);
    var anyEqPro=eqPro&&(Math.abs(p.eqProSub||0)>0.05||Math.abs(p.eqProBody||0)>0.05||Math.abs(p.eqProMud||0)>0.05||Math.abs(p.eqProMid||0)>0.05||Math.abs(p.eqProPres||0)>0.05||Math.abs(p.eqProDeEss||0)>0.05||Math.abs(p.eqProAir||0)>0.05||(p.eqProHP&&Math.abs(p.eqProHP-75)>2));
    if(this._fbHP){
      var hpFreq=15;
      if(p.loudMax)hpFreq=Math.max(hpFreq,Number(p.loudHP)||120);
      if(p.preset1Active)hpFreq=Math.max(hpFreq,188);
      if(anyEqPro&&p.eqProHP>20)hpFreq=Math.max(hpFreq,Number(p.eqProHP));
      this._fbHP.frequency.setTargetAtTime(hpFreq,t0,0.015);
    }
    if(this._fbLow){
      var lowG=(anyEqPro?((Number(p.eqProSub)||0)+(Number(p.eqProBody)||0)*0.6):((Number(p.bassGain)||0)+(Number(p.eqBody)||0)*0.5))+(p.micYetiClassic?3.0:0)+(p.useBlazin?-1.5:0);
      this._fbLow.gain.setTargetAtTime(Math.max(-18,Math.min(18,lowG)),t0,0.015);
    }
    if(this._fbMid){
      var midG=(anyEqPro?(Number(p.eqProMud)||0):(Number(p.eqMud)||0))+(p.micYetiClassic?-2.5:0)+(p.useBlazin?-3.0:0);
      this._fbMid.gain.setTargetAtTime(Math.max(-18,Math.min(18,midG)),t0,0.015);
    }
    if(this._fbPres){
      var presG=(anyEqPro?(Number(p.eqProPres)||0):(Number(p.eqPresence)||0))+(p.loudMax?(Number(p.loudPres)||4):0)+(p.micYetiClassic?3.0:0)+(p.useBlazin?2.5:0);
      this._fbPres.gain.setTargetAtTime(Math.max(-18,Math.min(18,presG)),t0,0.015);
    }
    if(this._fbHigh){
      var highG=(anyEqPro?((Number(p.eqProAir)||0)+(Number(p.eqProDeEss)||0)*0.4):((Number(p.trebleGain)||0)+(Number(p.eqBite)||0)*0.5))+(p.useBlazin?3.0:0)+(p.useSweetChain?3.0:0);
      this._fbHigh.gain.setTargetAtTime(Math.max(-18,Math.min(18,highG)),t0,0.015);
    }

    if(this.x10FastShaper){
      // v10.27 SHAKAZ FLOAT32 UNCLIPPED (>0 dBFS): never clamp FastBus with a ±1.0 WaveShaper!
      if(this._lastFastClipKey!=='OFF'){
        this._lastFastClipKey='OFF';
        this.x10FastShaper.curve=null;
      }
    }
    if(this._retryShakazTap&&!this._shakazTapAttached){try{this._retryShakazTap();}catch(_){}}

    if(this._panRack&&this.engineCtx){try{window.__landerApplyPanRack(this._panRack,this.engineCtx);}catch(_){}}
    if(this._fbPan){
      var panVal=0;
      if(p.outputRouting==='Solo L')panVal=-1;
      else if(p.outputRouting==='Solo R')panVal=1;
      else if(p.outputRouting!=='Mono'){
        var px=isFinite(p.micPosX)?(Number(p.micPosX)/10):0;
        var ih=isFinite(p.micInHeadPan)?Number(p.micInHeadPan):0;
        panVal=Math.max(-1,Math.min(1,px+ih));
      }
      this._fbPan.pan.setTargetAtTime(panVal,t0,0.015);
    }
    if(this.x10FastGain){
      try{
        var wantMono=(p.outputRouting==='Mono');
        if(this._fbMono!==wantMono){
          this._fbMono=wantMono;
          this.x10FastGain.channelCount=wantMono?1:2;
          this.x10FastGain.channelCountMode='explicit';
        }
      }catch(_){}
    }

    if(this._fbReverb){this._applyFastReverb(this._fbReverb,ctx,p);}
    var mp3Base=(Number(p.mp3Vol!==undefined?p.mp3Vol:3)||3)*Math.pow(10,(Number(p.mp3DbBoost)||0)/20)*1.45;
    var doSwap=Boolean(this._swapActive);
    if(this.mp3InputNode){this.mp3InputNode.gain.setTargetAtTime((this.isMp3Playing&&!doSwap)?mp3Base:0,t0,0.012);}
    if(this.mp3InputNode2){this.mp3InputNode2.gain.setTargetAtTime((doSwap&&this.isMp3Playing2)?mp3Base:0,t0,0.012);}
    this._syncSelfMonitor();
  }catch(_){}
},
_cancelDisengage:function(){
  if(this._disengageTimer){clearTimeout(this._disengageTimer);this._disengageTimer=null;}
},
_restoreDiscordOriginalSenders:function(fallbackTrack){
  var pcs=[];
  if(typeof NET==='object'&&NET&&Array.isArray(NET.pcs)){
    NET.pcs.forEach(function(p){if(p&&!p.__landerSelfLoopback&&pcs.indexOf(p)===-1)pcs.push(p);});
  }
  if(window.__landerAllPCs&&typeof window.__landerAllPCs.forEach==='function'){
    window.__landerAllPCs.forEach(function(p){if(p&&!p.__landerSelfLoopback&&pcs.indexOf(p)===-1)pcs.push(p);});
  }
  var fn=window.__yexOrigRT||(window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack);
  pcs.forEach(function(pc){
    try{
      if(!pc||pc.__landerSelfLoopback||pc.connectionState==='closed'||pc.signalingState==='closed')return;
      var senders=typeof pc.getSenders==='function'?pc.getSenders():[];
      for(var i=0;i<senders.length;i++){
        var s=senders[i];
        if(!s||typeof s.replaceTrack!=='function')continue;
        var orig=(s.__yexDiscordOrigTrack&&s.__yexDiscordOrigTrack.readyState==='live')?s.__yexDiscordOrigTrack
          :((pc.__yexDiscordOrigTrack&&pc.__yexDiscordOrigTrack.readyState==='live')?pc.__yexDiscordOrigTrack:fallbackTrack);
        if(!orig||orig.kind!=='audio'||s.track===orig)continue;
        if(s.track&&s.track.kind!=='audio')continue;
        (fn||s.replaceTrack).call(s,orig).catch(function(){});
      }
    }catch(_){}
  });
},
_scheduleDisengageToCleanRaw:function(){
  var self=this;
  if(!this._dspEngaged||this._upgradingDSP)return;
  if(!this._rawStream)return;
  this._cancelDisengage();
  this._disengageTimer=setTimeout(function(){
    self._disengageTimer=null;
    try{
      if(!self._dspEngaged||self._upgradingDSP||self._needsAnyProcessing())return;
      var raw=self._rawStream;
      if(!raw)return;
      var rt=raw.getAudioTracks&&raw.getAudioTracks().find(function(t){return t&&t.readyState==='live';});
      if(!rt)return;
      self._dspEngaged=false;
      self._isFastBus=false;
      window.__landerHookDspEngaged=false;
      if(typeof window.__landerSyncNativeMicDsp==='function'){try{window.__landerSyncNativeMicDsp();}catch(_){}}
      if(typeof window.__landerRefreshNativeTxTap==='function'){try{window.__landerRefreshNativeTxTap();}catch(_){}}
      if(typeof window.__landerSyncWebKitVadGate==='function'){try{window.__landerSyncWebKitVadGate();}catch(_){}}
      self.processedStream=raw;
      self._outTrack=rt;
      if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(raw,!raw.__landerIsNativeMicStream);}catch(_){}}
      self._restoreDiscordOriginalSenders(rt);
      try{if(self._persistentMicSrc)self._persistentMicSrc.disconnect();}catch(_){}
      // v12.36.1: NEVER call engineCtx.suspend() on iOS WKWebView — suspending an AudioContext
      // that created a MediaStreamSource from rawStream freezes CoreAudio input capture!
    }catch(_){}
  },420);
},
_engageFastBusFromRaw:function(){
  var self=this;
  this._cancelDisengage();
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._rawStream)return Promise.resolve(null);
  var raw=this._rawStream;
  var liveRaw=Boolean(raw&&(raw.__landerIsNativeMicStream||(raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';}))));
  if(!liveRaw)return Promise.resolve(null);
  this._upgradingDSP=true;
  this._dspEngaged=true;
  this._upgradePromise=this.build(raw,false).then(function(newStream){
    self._upgradingDSP=false;
    self._upgradePromise=null;
    self.processedStream=newStream;
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(newStream,false);}catch(_){}}
    var nt=newStream&&newStream.getAudioTracks&&newStream.getAudioTracks()[0];
    self._swapActiveSendersTrack(nt);
    try{self._syncSelfMonitor();}catch(_){}
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
_engageDSPFromRaw:function(){
  var self=this;
  this._cancelDisengage();
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._rawStream)return Promise.resolve(null);
  var raw=this._rawStream;
  var liveRaw=Boolean(raw&&(raw.__landerIsNativeMicStream||(raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';}))));
  if(!liveRaw)return Promise.resolve(null);
  this._upgradingDSP=true;
  this._dspEngaged=true;
  this._upgradePromise=this.build(raw,true).then(function(newStream){
    self._upgradingDSP=false;
    self._upgradePromise=null;
    self.processedStream=newStream;
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(newStream,false);}catch(_){}}
    var nt=newStream&&newStream.getAudioTracks&&newStream.getAudioTracks()[0];
    self._swapActiveSendersTrack(nt);
    try{self._syncSelfMonitor();}catch(_){}
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
_upgradeFromFastBus:function(){
  var self=this;
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._isFastBus)return Promise.resolve(this.processedStream||null);
  var raw=this._rawStream;
  var liveRaw=Boolean(raw&&(raw.__landerIsNativeMicStream||(raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';}))));
  var getRaw=function(){
    if(liveRaw)return Promise.resolve(raw);
    if(typeof window.__yex_nativeGUM==='function'){
      return window.__yex_nativeGUM({audio:{echoCancellation:false,noiseSuppression:false,autoGainControl:false}}).then(function(fresh){
        self._rawStream=fresh;
        return fresh;
      }).catch(function(){return raw;});
    }
    return Promise.resolve(raw);
  };
  this._upgradingDSP=true;
  this._dspEngaged=true;
  this._upgradePromise=getRaw().then(function(useRaw){
    if(!useRaw)return self.processedStream||null;
    return self.build(useRaw,true);
  }).then(function(newStream){
    self._upgradingDSP=false;
    self._upgradePromise=null;
    if(!newStream)return self.processedStream||null;
    self.processedStream=newStream;
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(newStream,false);}catch(_){}}
    var nt=newStream&&newStream.getAudioTracks&&newStream.getAudioTracks()[0];
    self._swapActiveSendersTrack(nt);
    try{self._syncSelfMonitor();}catch(_){}
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
build:function(stream,forceFull){
  var self=this;
  this._rawStream=stream;
  this._dspEngaged=true;
  window.__landerHookDspEngaged=true;
  if(typeof window.__landerSyncNativeMicDsp==='function'){try{window.__landerSyncNativeMicDsp();}catch(_){}}
  if(typeof window.__landerSyncWebKitVadGate==='function'){try{window.__landerSyncWebKitVadGate();}catch(_){}}
  try{
    if(stream&&typeof stream.getAudioTracks==='function'){
      stream.getAudioTracks().forEach(function(t){if(t&&t.__landerVolMuted){t.__landerVolMuted=false;t.enabled=true;}});
    }
  }catch(_){}
  if(!this.engineCtx||this.engineCtx.state==='closed'){
    var Ctx=window.AudioContext||window.webkitAudioContext;
    if(window.__landerSharedAudioCtx&&window.__landerSharedAudioCtx.state!=='closed'){
      this.engineCtx=window.__landerSharedAudioCtx;
    }else if(window.__landerPreUnlockedCtx&&window.__landerPreUnlockedCtx.state!=='closed'){
      this.engineCtx=window.__landerPreUnlockedCtx;
    }else{
      try{this.engineCtx=new Ctx({latencyHint:'interactive',sampleRate:48000});}catch(e){this.engineCtx=new Ctx();}
    }
    window.__landerSharedAudioCtx=this.engineCtx;
    this._workletsLoaded=false;
    this.engineCtx.__yexEngineCtx=true;
    window.DiscordContext=this.engineCtx;
  }
  var ctx=this.engineCtx;
  this._lastSampleRate=ctx.sampleRate;
  ctx.onstatechange=function(){
    if(ctx.state==='suspended'||ctx.state==='interrupted'){ctx.resume().catch(function(){});}
  };
  if(ctx.state!=='running'){ctx.resume().catch(function(){});}

  var master=this._ensureMasterDest(ctx);

  // v10.23 ZERO-WORKLET PRO AUDIO BUS -> feeds persistent master.bus (same track & same selfMonitor as Full DSP!)
  if(!forceFull&&!this._needsFullDSP()){
    this.cleanupOldNodes();
    this._isFastBus=true;
    this._lastFastClipKey='';
    var st2=function(n){try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;};
    var fSource=this._acquireInputSource(ctx,stream);

    var initMuteMic=Boolean(P.micMutedManual)||(Boolean(P.muteMicOnMp3)&&(self.isMp3Playing||self.isMp3Playing2));
    var fMicMuteGain=st2(ctx.createGain());fMicMuteGain.gain.value=initMuteMic?0.0:1.0;
    var fGain=st2(ctx.createGain());fGain.gain.value=1.0;
    var fHP=st2(ctx.createBiquadFilter());fHP.type='highpass';fHP.frequency.value=15;fHP.Q.value=0.707;
    var fLow=st2(ctx.createBiquadFilter());fLow.type='lowshelf';fLow.frequency.value=160;fLow.gain.value=0;
    var fMid=st2(ctx.createBiquadFilter());fMid.type='peaking';fMid.frequency.value=480;fMid.Q.value=1.2;fMid.gain.value=0;
    var fPres=st2(ctx.createBiquadFilter());fPres.type='peaking';fPres.frequency.value=3000;fPres.Q.value=0.95;fPres.gain.value=0;
    var fHigh=st2(ctx.createBiquadFilter());fHigh.type='highshelf';fHigh.frequency.value=8000;fHigh.gain.value=0;
    var fShaper=st2(ctx.createWaveShaper());fShaper.oversample='none';fShaper.curve=null;
    var fPan=(typeof ctx.createStereoPanner==='function')?ctx.createStereoPanner():null;
    if(fPan)fPan.pan.value=0;

    var mp3In=st2(ctx.createGain());mp3In.gain.value=0;
    var mp3In2=st2(ctx.createGain());mp3In2.gain.value=0;
    self._ensureMp3Elements(ctx,mp3In,mp3In2);

    var fVol=st2(ctx.createGain());
    var initVol=(typeof window.__landerDiscordInputGain==='number'&&isFinite(window.__landerDiscordInputGain))
      ?window.__landerDiscordInputGain
      :((typeof window.__landerDiscordInputVol==='number'&&isFinite(window.__landerDiscordInputVol))?window.__landerDiscordInputVol:1.0);
    fVol.gain.value=Math.max(0,Math.min(10.0,initVol));

    // v11.2 CLEAN PRE-DRIVE REVERB: Mic + MP3 enter fReverb BEFORE fGain -> EQ -> fShaper -> Pan -> fPanRack
    // -> 100% clean studio reverb at 0 dB; saturates naturally together with your voice when YOU push dB/drive!
    var fReverb=self._createFastReverb(ctx);
    fSource.connect(fMicMuteGain);
    self._startRawMicZeroWatchdog(ctx,fSource);
    fMicMuteGain.connect(fReverb.in);
    mp3In.connect(fReverb.in);
    mp3In2.connect(fReverb.in);
    fReverb.out.connect(fGain);
    fGain.connect(fHP);
    fHP.connect(fLow);
    fLow.connect(fMid);
    fMid.connect(fPres);
    fPres.connect(fHigh);
    fHigh.connect(fShaper);
    var fPanRack=window.__landerCreatePanRack(ctx);
    var fbRecDest=null;
    try{fbRecDest=ctx.createMediaStreamDestination();fbRecDest.__landerIgnoreTxSniff=true;fMicMuteGain.connect(fbRecDest);self.micRecordStream=fbRecDest.stream;}catch(_){}
    if(fPan){
      fShaper.connect(fPan);
      fPan.connect(fPanRack.input);
    }else{
      fShaper.connect(fPanRack.input);
    }
    fPanRack.output.connect(fVol);
    fVol.connect(master.bus);
    self._panRack=fPanRack;
    self._fbReverb=fReverb;
    window.__landerApplyPanRack(fPanRack,ctx);
    self._applyFastReverb(fReverb,ctx,P);

    self._fastBusNodes=[fSource,fMicMuteGain,fGain,fHP,fLow,fMid,fPres,fHigh,fShaper,fPan,mp3In,mp3In2,fVol,fbRecDest].concat(fPanRack.nodes,fReverb.nodes);
    self._fbMicMuteGain=fMicMuteGain;
    self.x10FastGain=fGain;
    self.x10FastShaper=fShaper;
    self._fbHP=fHP;self._fbLow=fLow;self._fbMid=fMid;self._fbPres=fPres;self._fbHigh=fHigh;self._fbPan=fPan;
    self.mp3InputNode=mp3In;self.mp3InputNode2=mp3In2;self.mp3Nodes={input:mp3In};
    self.selfMonitorGain=master.selfMon;
    self.discordInputVolGain=fVol;
    self._pullAnchor=master.anchor;
    self._rawProbe=master.probe;
    self._outProbe=master.probe;
    self.micLevelAnalyser=master.probe;
    self.finalGain=fVol;
    self._fastMerger=null;
    self._directBypassActive=false;
    self._directBypassGain=null;
    window.BienNodes={source:fSource,micSourceGain:fGain,shaper:fShaper,dest:master.dest,n_gain:fGain,n_out:fGain,n_mic_gain:fGain,micDry:fReverb.dry,micWet:fReverb.wet,selfMonitorGain:master.selfMon,_isFastBus:true};
    self._applyX10ToFastBus();
    P.micMuted=false;self._lastMuteState=false;
    self.processedStream=master.dest.stream;
    try{self.processedStream.__landerIsLocalMic=true;}catch(_){}
    self._outTrack=master.dest.stream.getAudioTracks()[0];
    try{if(self._outTrack)self._outTrack.__landerIsLocalMic=true;}catch(_){}
    if(self._outTrack&&!self._outTrack.__yexHooked){
      try{
        var ftr=self._outTrack;ftr.__yexHooked=true;var _fe=ftr.enabled;
        Object.defineProperty(ftr,'enabled',{configurable:true,get:function(){return _fe;},set:function(v){_fe=v;try{self.handleMute(v===false);}catch(_){}}});
      }catch(_){}
    }
    self.setupMuteDetector();
    if(!self._iosWatchStarted){self.installVisibilityHandlers();self._iosWatchStarted=true;}
    return Promise.resolve(master.dest.stream);
  }
  var wantWL=this._needsAudioWorklets();
  var prepWL=wantWL?this.loadWorklets(ctx):Promise.resolve();
  return prepWL.then(function(){
    // Atomic swap: only tear down previous Fast-Bus/Full-DSP nodes RIGHT before wiring the new chain!
    self.cleanupOldNodes();
    self._isFastBus=false;
    self._fullBuiltWithWorklets=Boolean(wantWL&&self._workletsLoaded);
    var source=self._acquireInputSource(ctx,stream);
var dest=master.dest;
var initFullMute=Boolean(P.micMutedManual)||(Boolean(P.muteMicOnMp3)&&(self.isMp3Playing||self.isMp3Playing2));
var micOnlyMute=ctx.createGain();micOnlyMute.gain.value=initFullMute?0:1;
var micSourceGain=ctx.createGain();
var x10Shaper=ctx.createWaveShaper();x10Shaper.oversample='none';x10Shaper.curve=null;
var x10PostGain=ctx.createGain();x10PostGain.gain.value=1;
self.micOnlyMute=micOnlyMute;
self.x10Shaper=x10Shaper;self.x10PostGain=x10PostGain;self._lastX10OdOn=false;self._lastX10OdGain=1;
self.micPitchNode=self._fullBuiltWithWorklets?self.createNode(ctx,'pitch-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
self.autoTuneNode=self._fullBuiltWithWorklets?self.createNode(ctx,'autotune-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
self.micGateNode=self._fullBuiltWithWorklets?self.createNode(ctx,'rnnoise-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();if(self.micGateNode.port){self.micGateNode.setAmount=function(a){try{self.micGateNode.port.postMessage({amount:a,enabled:a>0.001});}catch(e){}};}
// v10.29 MP3 LEVEL PARITY: Mic goes through micOnlyMute -> micGateNode -> micSourceGain;
// MP3 A & B enter directly into micSourceGain (bypassing mic-only mute & voice noise gate)
// so MP3s receive the EXACT same Voice x10 + Gain + LoudMax + Shakaz >0 dBFS boost as your voice!
source.connect(micOnlyMute);
self._startRawMicZeroWatchdog(ctx,source);
micOnlyMute.connect(self.micGateNode);
self.micGateNode.connect(micSourceGain);
micSourceGain.connect(x10Shaper);
x10Shaper.connect(x10PostGain);
x10PostGain.connect(self.micPitchNode);
self.micPitchNode.connect(self.autoTuneNode);
self.mp3InputNode=ctx.createGain();self.mp3InputNode.gain.value=0;
if(!self._mp3Audio){
self._mp3Audio=new Audio();self._mp3Audio.__yexOwn=true;self._mp3Audio.playsInline=true;self._mp3Audio.setAttribute('playsinline','');self._mp3Audio.loop=true;self._mp3Audio.controls=false;self._mp3Audio.volume=1;
document.body.appendChild(self._mp3Audio);
self._mp3SourceNode=ctx.createMediaElementSource(self._mp3Audio);
if(self._pendingMp3Url){self._mp3Audio.src=self._pendingMp3Url;self._pendingMp3Url=null;}
}else{try{self._mp3SourceNode.disconnect();}catch(e){}}
try{self._mp3SourceNode.disconnect();}catch(e){}
self._mp3SourceNode.connect(self.mp3InputNode);
self.mp3InputNode2=ctx.createGain();self.mp3InputNode2.gain.value=0;
if(!self._mp3Audio2){
self._mp3Audio2=new Audio();self._mp3Audio2.__yexOwn=true;self._mp3Audio2.playsInline=true;self._mp3Audio2.setAttribute('playsinline','');self._mp3Audio2.loop=true;self._mp3Audio2.controls=false;self._mp3Audio2.volume=1;
document.body.appendChild(self._mp3Audio2);
self._mp3SourceNode2=ctx.createMediaElementSource(self._mp3Audio2);
if(self._pendingMp3Url2){self._mp3Audio2.src=self._pendingMp3Url2;self._pendingMp3Url2=null;}
}else{try{self._mp3SourceNode2.disconnect();}catch(e){}}
try{self._mp3SourceNode2.disconnect();}catch(e){}
self._mp3SourceNode2.connect(self.mp3InputNode2);
var pitchLP=ctx.createBiquadFilter();pitchLP.type='lowpass';pitchLP.frequency.value=16000;pitchLP.Q.value=0.7;
self.autoTuneNode.connect(pitchLP);
self.mp3InputNode.connect(micSourceGain);self.mp3InputNode2.connect(micSourceGain);
var micRouter=self.createRouterMatrix(ctx);
micRouter.gLL.gain.value=1;micRouter.gLR.gain.value=0;micRouter.gRL.gain.value=0;micRouter.gRR.gain.value=1;
var micUpmix=ctx.createGain();micUpmix.channelCount=2;micUpmix.channelCountMode='explicit';micUpmix.channelInterpretation='speakers';
pitchLP.connect(micUpmix);micUpmix.connect(micRouter.in);
var preamp=ctx.createGain();preamp.gain.value=1;micRouter.out.connect(preamp);
var fullReverb=self._createFastReverb(ctx);
preamp.connect(fullReverb.in);
var micDry=fullReverb.dry,micWet=fullReverb.wet,micReverb=fullReverb;
self._fullReverb=fullReverb;
var n_pre=ctx.createGain();
var n_bass=ctx.createBiquadFilter();n_bass.type='highpass';n_bass.frequency.value=80;n_bass.Q.value=0.5;
var eq1=ctx.createBiquadFilter();eq1.type='peaking';eq1.frequency.value=200;eq1.Q.value=1.2;
var eq2=ctx.createBiquadFilter();eq2.type='peaking';eq2.frequency.value=500;eq2.Q.value=1.5;
var eq3=ctx.createBiquadFilter();eq3.type='peaking';eq3.frequency.value=3000;eq3.Q.value=1;
var eq4=ctx.createBiquadFilter();eq4.type='highshelf';eq4.frequency.value=8000;
var eq5=ctx.createBiquadFilter();eq5.type='peaking';eq5.frequency.value=7500;eq5.Q.value=2.5;
var bassShelf=ctx.createBiquadFilter();bassShelf.type='lowshelf';bassShelf.frequency.value=120;bassShelf.gain.value=0;
var trebleShelf=ctx.createBiquadFilter();trebleShelf.type='highshelf';trebleShelf.frequency.value=8000;trebleShelf.gain.value=0;
var blazinPreamp=ctx.createGain();var n_gain=ctx.createGain();
var overDist=ctx.createWaveShaper();
var overLimiter=ctx.createGain();overLimiter.gain.value=1;
overLimiter.attack={value:0};overLimiter.release={value:0};overLimiter.knee={value:0};overLimiter.ratio={value:1};overLimiter.threshold={value:0};/* v10.26 zero-limiter */
var micAntiAlias=ctx.createBiquadFilter();micAntiAlias.type='lowpass';micAntiAlias.frequency.value=20000;micAntiAlias.Q.value=0.5;
fullReverb.out.connect(n_pre);n_pre.connect(n_bass);n_bass.connect(eq1);eq1.connect(eq2);eq2.connect(eq3);eq3.connect(eq4);eq4.connect(eq5);eq5.connect(bassShelf);bassShelf.connect(trebleShelf);trebleShelf.connect(blazinPreamp);blazinPreamp.connect(n_gain);n_gain.connect(overDist);
self.overMakeup=ctx.createGain();self.overMakeup.gain.value=1;
overDist.connect(self.overMakeup);self.overMakeup.connect(overLimiter);overLimiter.connect(micAntiAlias);
self.hardClipperNode=self._fullBuiltWithWorklets?self.createNode(ctx,'hybrid-clip-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
micAntiAlias.connect(self.hardClipperNode);
self.clipperMakeup=ctx.createGain();self.clipperMakeup.gain.value=2.5;
self.hardClipperNode.connect(self.clipperMakeup);
var clipperHighCut=ctx.createBiquadFilter();clipperHighCut.type='lowpass';clipperHighCut.frequency.value=18000;clipperHighCut.Q.value=0.5;
self.clipperMakeup.connect(clipperHighCut);
var sweetPreampNode=ctx.createGain();sweetPreampNode.gain.value=1;
var sweetLowShelf=ctx.createBiquadFilter();sweetLowShelf.type='lowshelf';sweetLowShelf.frequency.value=200;sweetLowShelf.gain.value=0;
var sweetMidPeak=ctx.createBiquadFilter();sweetMidPeak.type='peaking';sweetMidPeak.frequency.value=800;sweetMidPeak.Q.value=0.7;sweetMidPeak.gain.value=0;
var sweetHighShelf=ctx.createBiquadFilter();sweetHighShelf.type='highshelf';sweetHighShelf.frequency.value=4000;sweetHighShelf.gain.value=0;
var sweetGainNode=ctx.createGain();sweetGainNode.gain.value=1;
clipperHighCut.connect(sweetPreampNode);sweetPreampNode.connect(sweetLowShelf);sweetLowShelf.connect(sweetMidPeak);sweetMidPeak.connect(sweetHighShelf);sweetHighShelf.connect(sweetGainNode);
var krystalInput=ctx.createGain(),krystalOutput=ctx.createGain();
var krystalLow=ctx.createBiquadFilter();krystalLow.type='lowshelf';krystalLow.frequency.value=200;krystalLow.gain.value=0;
var krystalMid=ctx.createBiquadFilter();krystalMid.type='peaking';krystalMid.frequency.value=800;krystalMid.Q.value=0.7;krystalMid.gain.value=0;
var krystalHigh=ctx.createBiquadFilter();krystalHigh.type='highshelf';krystalHigh.frequency.value=P.krystalTone;krystalHigh.gain.value=0;
sweetGainNode.connect(krystalInput);krystalInput.connect(krystalLow);krystalLow.connect(krystalMid);krystalMid.connect(krystalHigh);krystalHigh.connect(krystalOutput);
self.krystalLow=krystalLow;self.krystalMid=krystalMid;self.krystalHigh=krystalHigh;
var krystalWShaper=ctx.createWaveShaper();
krystalWShaper.curve=P.krystalEnabled?self.makeKrystalCurve(P.krystalWDrive):null;
var krystalWTone=ctx.createBiquadFilter();
krystalWTone.type='peaking';krystalWTone.Q.value=1;krystalWTone.frequency.value=P.krystalWTone;
var krystalWMix=ctx.createGain();krystalWMix.gain.value=0;
self.krystalWShaper=krystalWShaper;self.krystalWTone=krystalWTone;self.krystalWMix=krystalWMix;
var micInHeadPanner=ctx.createStereoPanner();
var inHeadBase=ctx.createConstantSource();inHeadBase.offset.value=0;
try{inHeadBase.connect(micInHeadPanner.pan);}catch(e){}
inHeadBase.start();
var micInHeadLfo=ctx.createOscillator();micInHeadLfo.type='sine';
var micInHeadGain=ctx.createGain();micInHeadGain.gain.value=0;
micInHeadLfo.connect(micInHeadGain);
try{micInHeadGain.connect(micInHeadPanner.pan);}catch(e){}
micInHeadLfo.start();
var micPanner=ctx.createPanner();
try{micPanner.panningModel='HRTF';}catch(_){micPanner.panningModel='equalpower';}micPanner.distanceModel='inverse';micPanner.refDistance=1;micPanner.maxDistance=10000;micPanner.rolloffFactor=0.35;micPanner.coneInnerAngle=360;micPanner.coneOuterAngle=0;micPanner.coneOuterGain=0;
var hasPosX=!!(micPanner.positionX);
var micBaseX,micBaseY,micLfoX,micGainX,micLfoY,micGainY;
if(hasPosX){
micBaseX=ctx.createConstantSource();micBaseX.offset.value=0;
micBaseY=ctx.createConstantSource();micBaseY.offset.value=0;
try{micBaseX.connect(micPanner.positionX);}catch(e){}
try{micBaseY.connect(micPanner.positionY);}catch(e){}
micBaseX.start();micBaseY.start();
micLfoX=ctx.createOscillator();micLfoX.type='sine';micGainX=ctx.createGain();micGainX.gain.value=0;
micLfoX.connect(micGainX);try{micGainX.connect(micPanner.positionX);}catch(e){}micLfoX.start();
micLfoY=ctx.createOscillator();micLfoY.type='sine';micGainY=ctx.createGain();micGainY.gain.value=0;
micLfoY.connect(micGainY);try{micGainY.connect(micPanner.positionY);}catch(e){}micLfoY.start();
}else{
micBaseX=ctx.createConstantSource();micBaseX.offset.value=0;micBaseX.start();
micBaseY=ctx.createConstantSource();micBaseY.offset.value=0;micBaseY.start();
micLfoX=ctx.createOscillator();micLfoX.type='sine';micLfoX.start();micGainX=ctx.createGain();micGainX.gain.value=0;
micLfoY=ctx.createOscillator();micLfoY.type='sine';micLfoY.start();micGainY=ctx.createGain();micGainY.gain.value=0;
try{micPanner.setPosition(0,0,0);}catch(e){}
if(self._iosPannerInterval)clearInterval(self._iosPannerInterval);
var _lastPx=null,_lastPy=null,_lastPz=null,_iosPanSkip=0;
self._iosPannerInterval=setInterval(function(){
try{
if(document.hidden||(!P.micAutoPan&&!P.micXMod&&!P.micYMod&&!P.micAutoDodge&&!P.micPanToOpponent&&!P.micPosX&&!P.micPosY&&!P.micPosZ))return;
if(!P.micAutoPan&&!P.micAutoDodge&&!P.micPanToOpponent){_iosPanSkip=(_iosPanSkip+1)%10;if(_iosPanSkip!==0)return;}
var gain=1+(P.micCombinePos?0.3:0);
var x=(P.micPosX||0)*gain;var y=(P.micPosY||0)*gain;var z=(P.micPosZ||0)*gain;
if(P.micAutoPan){var t=performance.now()/1000;x+=Math.sin(t*2*Math.PI*(P.micXModSpeed||0.5))*(P.micXMod||0);y+=Math.sin(t*2*Math.PI*(P.micYModSpeed||0.5))*(P.micYMod||0);}
var px=x*0.5,py=y*0.5,pz=(z===0?-1:z*0.5);
if(px===_lastPx&&py===_lastPy&&pz===_lastPz)return;
_lastPx=px;_lastPy=py;_lastPz=pz;
micPanner.setPosition(px,py,pz);
}catch(e){}
},50);
}
krystalOutput.connect(krystalWShaper);krystalWShaper.connect(krystalWTone);krystalWTone.connect(krystalWMix);
var krystalWDry=ctx.createGain();krystalWDry.gain.value=1;krystalOutput.connect(krystalWDry);
self.krystalWDry=krystalWDry;
var _s2=function(n){if(n)try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;};
var preStereoBus=_s2(ctx.createGain());
var preStereoBoost=_s2(ctx.createGain());preStereoBoost.gain.value=1;
krystalWMix.connect(preStereoBus);krystalWDry.connect(preStereoBus);
preStereoBus.connect(preStereoBoost);
self.preStereoBoost=preStereoBoost;
var mic3DInput=_s2(ctx.createGain());mic3DInput.gain.value=0;
var mic3DBypass=_s2(ctx.createGain());mic3DBypass.gain.value=1;
preStereoBoost.connect(mic3DInput);preStereoBoost.connect(mic3DBypass);
mic3DInput.connect(micPanner);micPanner.connect(micInHeadPanner);mic3DBypass.connect(micInHeadPanner);
var micPan=ctx.createStereoPanner();micPan.pan.value=0;
micInHeadPanner.connect(micPan);
var micStereoFX=self.createStereoFX(ctx);
micPan.connect(micStereoFX.in);
var noiseSrc={stop:function(){},disconnect:function(){}};var noiseGain=ctx.createGain();noiseGain.gain.value=0;
var n_mic_gain=ctx.createGain();
micStereoFX.out.connect(n_mic_gain);
self.micLevelAnalyser=master.probe;
var micRecordDest=ctx.createMediaStreamDestination();
n_mic_gain.connect(micRecordDest);
self.micRecordStream=micRecordDest.stream;
var n_out=ctx.createGain();
var outRouter=self.createRouterMatrix(ctx);
n_mic_gain.connect(outRouter.in);
self.micPostPan=ctx.createStereoPanner();self.micPostPan.pan.value=0;
outRouter.out.connect(self.micPostPan);
var paniR=self.createRouterMatrix(ctx);
paniR.gLL.gain.value=1;paniR.gLR.gain.value=0;paniR.gRL.gain.value=0;paniR.gRR.gain.value=1;
_s2(n_mic_gain);_s2(n_out);
var paniLofi=_s2(ctx.createBiquadFilter());paniLofi.type='lowpass';paniLofi.frequency.value=20000;paniLofi.Q.value=0.7;
self.micPostPan.connect(paniLofi);paniLofi.connect(paniR.in);
var polSplit=ctx.createChannelSplitter(2),polMerge=ctx.createChannelMerger(2),polGainL=ctx.createGain(),polGainR=ctx.createGain();
paniR.out.connect(polSplit);polSplit.connect(polGainL,0);polSplit.connect(polGainR,1);
polGainL.connect(polMerge,0,0);polGainR.connect(polMerge,0,1);var fullPanRack=window.__landerCreatePanRack(ctx);polMerge.connect(fullPanRack.input);fullPanRack.output.connect(n_out);self._panRack=fullPanRack;window.__landerApplyPanRack(fullPanRack,ctx);
self.polarityNode={port:{postMessage:function(m){var t0=ctx.currentTime;if(m.gL!==undefined){try{polGainL.gain.cancelScheduledValues(t0);}catch(_){}polGainL.gain.value=m.gL;}if(m.gR!==undefined){try{polGainR.gain.cancelScheduledValues(t0);}catch(_){}polGainR.gain.value=m.gR;}}}};
window.PaniNodes={router:paniR,lofiFilter:paniLofi,polarityNode:self.polarityNode};
self.masterMakeup=_s2(ctx.createGain());self.masterMakeup.gain.value=1;
n_out.connect(self.masterMakeup);
var masterLimiter=_s2(ctx.createGain());masterLimiter.gain.value=1;
masterLimiter.threshold={value:0};masterLimiter.knee={value:0};masterLimiter.ratio={value:1};masterLimiter.attack={value:0};masterLimiter.release={value:0};/* v10.26 zero-limiter */
self.masterMakeup.connect(masterLimiter);
self.finalGain=_s2(ctx.createGain());self.finalGain.gain.value=1;
masterLimiter.connect(self.finalGain);
var loudBypass=_s2(ctx.createGain());loudBypass.gain.value=P.loudMax?0:1;
var loudHP=_s2(ctx.createBiquadFilter());loudHP.type='highpass';loudHP.frequency.value=P.loudHP;loudHP.Q.value=0.7;
var loudPres=_s2(ctx.createBiquadFilter());loudPres.type='peaking';loudPres.frequency.value=2800;loudPres.Q.value=0.8;loudPres.gain.value=P.loudPres;
var loudPre=_s2(ctx.createGain());loudPre.gain.value=Math.pow(10,P.loudDrive/20);
var loudShaper=_s2(ctx.createWaveShaper());loudShaper.curve=null;loudShaper.oversample='none';/* v10.26 raw Float32 unclipped */
var loudOut=_s2(ctx.createGain());loudOut.gain.value=P.loudMax?1:0;
var loudMerge=_s2(ctx.createGain());
self.finalGain.connect(loudBypass);loudBypass.connect(loudMerge);
self.finalGain.connect(loudHP);loudHP.connect(loudPres);loudPres.connect(loudPre);loudPre.connect(loudShaper);loudShaper.connect(loudOut);loudOut.connect(loudMerge);
self._force2chNode=self._fullBuiltWithWorklets?self.createForce2CH(ctx):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
if(self._force2chNode.port){try{self._force2chNode.port.postMessage({autoDetect:false});}catch(e){}}
self.masterLimiter=masterLimiter;self.antiCutHP=_s2(ctx.createBiquadFilter());self.antiCutHP.type='highpass';self.antiCutHP.frequency.value=P.antiOvertalk?145:20;self.antiCutHP.Q.value=0.7;self.antiCutPres=_s2(ctx.createBiquadFilter());self.antiCutPres.type='peaking';self.antiCutPres.frequency.value=3000;self.antiCutPres.Q.value=0.85;self.antiCutPres.gain.value=P.antiOvertalk?(P.aoCut||6):0;self.antiCutAir=_s2(ctx.createBiquadFilter());self.antiCutAir.type='highshelf';self.antiCutAir.frequency.value=5500;self.antiCutAir.gain.value=P.antiOvertalk?((P.aoCut||6)*0.45):0;self.stereoMaxNode=self._fullBuiltWithWorklets?self.createNode(ctx,'stereo-max'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();if(self.stereoMaxNode.port){try{self.stereoMaxNode.port.postMessage({on:!!P.antiOvertalk,driveDb:P.aoDrive||18,density:P.aoDensity!==undefined?P.aoDensity:0.75,ceil:0.996,clipMode:P.aoClipMode||'Hard',sideBoost:P.aoSide||1.0});}catch(_){}}loudMerge.connect(self.antiCutHP);self.antiCutHP.connect(self.antiCutPres);self.antiCutPres.connect(self.antiCutAir);self.antiCutAir.connect(self.stereoMaxNode);self.stereoMaxNode.connect(self._force2chNode);
self.discordInputVolGain=_s2(ctx.createGain());
var initFullVol=(typeof window.__landerDiscordInputGain==='number'&&isFinite(window.__landerDiscordInputGain))
  ?window.__landerDiscordInputGain
  :((typeof window.__landerDiscordInputVol==='number'&&isFinite(window.__landerDiscordInputVol))?window.__landerDiscordInputVol:1.0);
self.discordInputVolGain.gain.value=Math.max(0,Math.min(10.0,initFullVol));
self._force2chNode.connect(self.discordInputVolGain);
// v10.12 PERSISTENT MASTER OUTPUT: BOTH Discord WebRTC (master.dest) AND selfMonitor (master.selfMon)
// tap the EXACT SAME master.bus node -> 100% bit-for-bit identical audio, ZERO voice duplication!
self.discordInputVolGain.connect(master.bus);
self._pullAnchor=master.anchor;
self._rawProbe=master.probe;
self._outProbe=master.probe;
self._directBypassActive=false;
self._directBypassGain=null;
var selfMonitorGain=master.selfMon;
selfMonitorGain.gain.value=P.selfMonitor?P.selfMonitorVol:0;
self.selfMonitorGain=selfMonitorGain;
window.BienNodes={
source:source,micSourceGain:micSourceGain,x10Shaper:x10Shaper,x10PostGain:x10PostGain,micUpmix:micUpmix,preamp:preamp,micRouter:micRouter,
micStereoFX:micStereoFX,sweetPreampNode:sweetPreampNode,sweetLowShelf:sweetLowShelf,
sweetMidPeak:sweetMidPeak,sweetHighShelf:sweetHighShelf,sweetGainNode:sweetGainNode,
micInHeadPanner:micInHeadPanner,micInHeadLfo:micInHeadLfo,micInHeadGain:micInHeadGain,inHeadBase:inHeadBase,
n_pre:n_pre,n_bass:n_bass,eq1:eq1,eq2:eq2,eq3:eq3,eq4:eq4,eq5:eq5,bassShelf:bassShelf,trebleShelf:trebleShelf,
blazinPreamp:blazinPreamp,n_gain:n_gain,overDist:overDist,overLimiter:overLimiter,micAntiAlias:micAntiAlias,
n_mic_gain:n_mic_gain,n_out:n_out,dest:dest,micPanner:micPanner,micPan:micPan,
micLfoX:micLfoX,micGainX:micGainX,micLfoY:micLfoY,micGainY:micGainY,micBaseX:micBaseX,micBaseY:micBaseY,
noiseSrc:noiseSrc,noiseGain:noiseGain,micReverb:micReverb,micDry:micDry,micWet:micWet,
selfMonitorGain:selfMonitorGain,
krystalLow:krystalLow,krystalMid:krystalMid,krystalHigh:krystalHigh,
krystalWShaper:krystalWShaper,krystalWTone:krystalWTone,krystalWMix:krystalWMix,krystalWDry:krystalWDry,
mic3DInput:mic3DInput,mic3DBypass:mic3DBypass,outRouter:outRouter,
_force2chNode:self._force2chNode,
loudBypass:loudBypass,loudHP:loudHP,loudPres:loudPres,loudPre:loudPre,loudShaper:loudShaper,loudOut:loudOut,loudMerge:loudMerge
};
self.mp3Nodes={input:self.mp3InputNode};
try{self._syncSelfMonitor();}catch(_){}
if(ctx.state!=='running'&&ctx.state!=='closed'){ctx.resume().catch(function(){});}
self.update();
self.setupMuteDetector();
self.startMeter();
self.startAutoReapply();
if(!self._iosWatchStarted){self.installVisibilityHandlers();self._iosWatchStarted=true;}
self.applyIOSFix();
try{if(window.__yexReapply)window.__yexReapply();}catch(e){yexErr('reapply',e);}
P.micMuted=false;self._lastMuteState=false;
// v10.12: Keep AudioContext awake cleanly WITHOUT ever splicing dry mic on top of DSP (which caused voice echo!)
if(self._micSignalWatchdog)clearInterval(self._micSignalWatchdog);
self._micSignalWatchdog=setInterval(function(){
  try{
    if(!document.hidden&&window.__landerInVCFlag&&self.engineCtx&&self.engineCtx.state!=='closed'&&self.engineCtx.state!=='running'){
      self.engineCtx.resume().catch(function(){});
    }
  }catch(_){}
},6000);
self.processedStream=dest.stream;
try{self.processedStream.__landerIsLocalMic=true;}catch(_){}
self._outTrack=dest.stream.getAudioTracks()[0];
try{if(self._outTrack)self._outTrack.__landerIsLocalMic=true;}catch(_){}
if(self._outTrack){
try{
var tr=self._outTrack;
if(!tr.__yexHooked){
tr.__yexHooked=true;
var _e=tr.enabled;
Object.defineProperty(tr,'enabled',{configurable:true,get:function(){return _e;},set:function(v){_e=v;try{self.handleMute(v===false);}catch(e){}}});
}
}catch(e){}
}
return dest.stream;
});
},
togglePreset1:function(){
P.preset1Active=!P.preset1Active;
if(window.BienNodes)window.BienNodes.n_bass.frequency.value=P.preset1Active?188:80;
this.scheduleSave();
var b=document.getElementById('btnPreset1');
if(b){b.classList.toggle('gx-on',!!P.preset1Active);b.style.background='';}
},
togglePreset2:function(){
P.preset2Active=!P.preset2Active;
if(P.preset2Active){
this._savedPreset2={eqBody:P.eqBody,eqMud:P.eqMud,eqPresence:P.eqPresence,eqBite:P.eqBite,bassGain:P.bassGain,trebleGain:P.trebleGain};
var m={eqBody:2,eqMud:-3,eqPresence:3.5,eqBite:2,bassGain:2,trebleGain:2};
Object.keys(m).forEach(function(k){P[k]=m[k];var e=document.getElementById(k);if(e){e.value=m[k];var v=document.getElementById('v-'+k);if(v)v.innerText=m[k].toFixed(3);e.style.setProperty('--value',((m[k]-e.min)/(e.max-e.min)*100)+'%');}});
}else if(this._savedPreset2){
var s2=this._savedPreset2;
Object.keys(s2).forEach(function(k){P[k]=s2[k];var e=document.getElementById(k);if(e){e.value=s2[k];var v=document.getElementById('v-'+k);if(v)v.innerText=s2[k].toFixed(3);e.style.setProperty('--value',((s2[k]-e.min)/(e.max-e.min)*100)+'%');}});
this._savedPreset2=null;
}
this.update();this.scheduleSave();
var b=document.getElementById('btnPreset2');
if(b){b.classList.toggle('gx-on',!!P.preset2Active);b.style.background='';}
},
setupMuteDetector:function(){
if(this._muteInterval)clearInterval(this._muteInterval);
if(this._muteDebounce)clearTimeout(this._muteDebounce);
var self=this;
window.__landerOnDiscordSelfMute=function(m){try{window.__landerDiscordSelfMuted=Boolean(m);self.handleMute(Boolean(m));}catch(_){}};this._muteInterval=setInterval(function(){try{if(document.hidden||!self._outTrack)return;var m=(self._outTrack.enabled===false)||Boolean(window.__landerDiscordSelfMuted);self.handleMute(m);}catch(e){}},650);
},
update:function(){
try{
if(!this._dspEngaged){
  if(this._needsFullDSP()&&this._rawStream){this._engageDSPFromRaw();}
  else if(this._needsAnyProcessing()&&this._rawStream){this._engageFastBusFromRaw();}
  else if(P&&P.selfMonitor){this._syncSelfMonitor();}
  return;
}
if(!this._needsAnyProcessing()){
  this._scheduleDisengageToCleanRaw();
}else{
  this._cancelDisengage();
}
var b=window.BienNodes;
if(!b||!b.n_gain)return;
if(this.engineCtx&&this.engineCtx.state!=='running')this.engineCtx.resume().catch(function(){});if(this._isFastBus||b._isFastBus){if(this._needsFullDSP()){this._upgradeFromFastBus();return;}this._applyX10ToFastBus();return;}
if(!this._fullBuiltWithWorklets&&this._needsAudioWorklets()&&!this._upgradingDSP&&this._rawStream){
  this._isFastBus=true;
  this._upgradeFromFastBus();
  return;
}
this.initCurves();
var p=P;
if(b.outRouter)this.applyOutputRouting(p.outputRouting,b.outRouter);
var has3D=(p.micPosY!==0||p.micPosZ!==0||p.micAutoPan);
if(b.mic3DInput&&b.mic3DBypass){b.mic3DInput.gain.value=has3D?1:0;b.mic3DBypass.gain.value=has3D?0:1;}
var isMuted=!!p.micMutedManual;
var mp3Base=(Number(p.mp3Vol!==undefined?p.mp3Vol:3)||3)*Math.pow(10,(Number(p.mp3DbBoost)||0)/20)*1.45;
var doSwap=this._swapActive;
b.n_out.gain.value=1;
var _xCfg=window.__landerVoiceX10Config;
var _x10On=!!(_xCfg&&_xCfg.enabled);
var _x10g=_x10On?Math.max(1.0,Math.min(10.0,Number(_xCfg.gain)||1.0)):1.0;
var _x10Od=!!(_x10On&&_xCfg.overdrive);
var _mp3Live=Boolean(this.isMp3Playing||this.isMp3Playing2);
var _muteMic=isMuted||(p.muteMicOnMp3&&_mp3Live);
var _allMuted=Boolean(_muteMic&&!_mp3Live);
try{
  var _mp3Ch=(window.__landerHookMp3Playing!==_mp3Live);
  window.__landerHookMp3Playing=_mp3Live;
  var _micCh=(window.__landerHookMicHardMuted!==_muteMic);
  var _allCh=(window.__landerHookAllMuted!==_allMuted);
  window.__landerHookAllMuted=_allMuted;
  if((_micCh||_mp3Ch)&&typeof window.__landerSetHookMicHardMuted==='function'){window.__landerSetHookMicHardMuted(_muteMic);}
  if((_allCh||_micCh||_mp3Ch)&&typeof window.__landerSyncNativeAudioState==='function'){window.__landerSyncNativeAudioState();}
}catch(_){}
// v10.29 SHAKAZ FLOAT32 UNCLIPPED (>0 dBFS) + MP3 PARITY:
// Isolate _muteMic on micOnlyMute so MP3 A/B receive identical _xEffGain boost without ever being muted!
var _xEffGain=_x10Od?Math.min(24.0,_x10g*1.8):_x10g;
if(this.micOnlyMute){this.micOnlyMute.gain.value=_muteMic?0:1;}
b.micSourceGain.gain.value=_xEffGain;
if(b.x10PostGain)b.x10PostGain.gain.value=1;
if(b.x10Shaper&&b.x10Shaper.curve!==null){b.x10Shaper.curve=null;this._lastX10OdOn=false;}
if(this.masterLimiter){this.masterLimiter.threshold.value=0;this.masterLimiter.ratio.value=1;this.masterLimiter.knee.value=0;}
if(this._retryShakazTap&&!this._shakazTapAttached){try{this._retryShakazTap();}catch(_){}}
if(this._fullReverb&&this.engineCtx){this._applyFastReverb(this._fullReverb,this.engineCtx,p);}
if(this.mp3Nodes&&this.mp3Nodes.input)this.mp3Nodes.input.gain.value=(this.isMp3Playing&&!doSwap)?mp3Base:0;
if(this.mp3InputNode2)this.mp3InputNode2.gain.value=(doSwap&&this.isMp3Playing2)?mp3Base:0;
if(this.preStereoBoost)this.preStereoBoost.gain.setTargetAtTime(1,this.engineCtx.currentTime,0.02);
if(this.masterMakeup)this.masterMakeup.gain.setTargetAtTime(1,this.engineCtx.currentTime,0.02);
b.n_mic_gain.gain.value=1;
var effInHeadPan=p.micCombineInHead?Math.max(-1,Math.min(1,p.micInHeadPan*1.45)):p.micInHeadPan;
var effPos=1+(p.micCombinePos?0.3:0);
if(p.micCombineHaas&&p.outputRouting!=='Mono'){b.micStereoFX.oldHaasDelayL.delayTime.value=0.015;b.micStereoFX.oldHaasDelayR.delayTime.value=0.022;b.micStereoFX.oldHaasGainL.gain.value=0.45;b.micStereoFX.oldHaasGainR.gain.value=0.45;}else{b.micStereoFX.oldHaasGainL.gain.value=0;b.micStereoFX.oldHaasGainR.gain.value=0;}
if(p.preset2Active&&!p.micYetiClassic){b.eq1.gain.value=2;b.eq2.gain.value=-3;b.eq3.gain.value=3.5;b.eq5.gain.value=2;b.bassShelf.gain.value=2;b.trebleShelf.gain.value=2;}
else if(p.micYetiClassic){b.eq1.gain.value=4;b.eq2.gain.value=-3;b.eq3.gain.value=3;b.eq5.gain.value=2;}
else{b.eq1.gain.value=p.eqBody;b.eq2.gain.value=p.eqMud;b.eq3.gain.value=p.eqPresence;b.eq5.gain.value=p.eqBite;b.bassShelf.gain.value=p.bassGain;b.trebleShelf.gain.value=p.trebleGain;}
if(b.noiseGain)b.noiseGain.gain.value=0;
var driveLin=Math.pow(10,p.gain/20);
if(p.useOverMode){
b.overDist.curve=null;b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.12;b.n_gain.gain.value=Math.min(p.micDrive,80)*0.15;b.eq4.gain.value=6;
if(this.overMakeup)this.overMakeup.gain.value=5;
if(this.clipperMakeup)this.clipperMakeup.gain.value=1.5;
if(this.hardClipperNode&&this.hardClipperNode.parameters){var _d1=this.hardClipperNode.parameters.get('drive');if(_d1)_d1.value=1;}
if(b.sweetPreampNode){b.sweetPreampNode.gain.value=1;b.sweetLowShelf.gain.value=0;b.sweetMidPeak.gain.value=0;b.sweetHighShelf.gain.value=0;b.sweetGainNode.gain.value=1;}
}else if(p.useSweetChain){
b.overDist.curve=null;b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.15;b.n_gain.gain.value=driveLin;b.eq4.gain.value=2;
if(this.overMakeup)this.overMakeup.gain.value=1;
if(this.clipperMakeup)this.clipperMakeup.gain.value=1.2;
if(this.hardClipperNode&&this.hardClipperNode.parameters){var _d2=this.hardClipperNode.parameters.get('drive');if(_d2)_d2.value=1;}
if(b.sweetPreampNode){b.sweetPreampNode.gain.value=Math.pow(10,37.4/20);b.sweetLowShelf.gain.value=0.29;b.sweetMidPeak.gain.value=0.08;b.sweetHighShelf.gain.value=3.4;b.sweetGainNode.gain.value=Math.pow(10,4.8/20);}
}else{
b.overDist.curve=null;b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.15;b.n_gain.gain.value=driveLin;
if(this.overMakeup)this.overMakeup.gain.value=1;
if(this.clipperMakeup)this.clipperMakeup.gain.value=1.0;
if(this.hardClipperNode&&this.hardClipperNode.parameters){var _d3=this.hardClipperNode.parameters.get('drive');if(_d3)_d3.value=1;}
if(b.sweetPreampNode){b.sweetPreampNode.gain.value=1;b.sweetLowShelf.gain.value=0;b.sweetMidPeak.gain.value=0;b.sweetHighShelf.gain.value=0;b.sweetGainNode.gain.value=1;}
}
if(p.useBlazin&&!p.useOverMode&&!p.useSweetChain){b.eq1.gain.value=p.eqBody-1.9;b.eq2.gain.value=p.eqMud-3.7;b.eq3.gain.value=p.eqPresence+2.2;b.eq4.gain.value=4.4;b.eq5.gain.value=p.eqBite+2.8;b.blazinPreamp.gain.value=Math.pow(10,(15+p.gain*0.5)/20);}
else if(!p.useOverMode&&!p.useSweetChain){b.eq4.gain.value=2;b.blazinPreamp.gain.value=1;}
if(b.preamp){b.preamp.gain.value=p.preset2Active?Math.pow(10,2.5/20):1;}
// v10.13 ENGINE-SCOPE REVERB + CLIPPER + ANTI-OVERTALK (previously trapped inside UI.init() and dead in engineOnly!):
if(this.hardClipperNode&&this.hardClipperNode.parameters){
  try{
    var hcHard=Math.max(0,Math.min(1,(Number(p.clipHardness||200)-50)/950));
    var hcKnee=Math.max(0,Math.min(1,(Number(p.clipKnee||5))/40));
    var pH=this.hardClipperNode.parameters.get('hardness');if(pH)pH.value=hcHard;
    var pK=this.hardClipperNode.parameters.get('knee');if(pK)pK.value=hcKnee;
  }catch(_){}
}
if(this._fullReverb&&this.engineCtx){
  this._applyFastReverb(this._fullReverb,this.engineCtx,p);
}
if(this._panRack&&this.engineCtx){try{window.__landerApplyPanRack(this._panRack,this.engineCtx);}catch(_){}}
if(this.stereoMaxNode&&this.stereoMaxNode.port){
  var aoOn=!!p.antiOvertalk;
  var aoSide=window.__yexPnpSolo?1.0:Math.min(1.8,Number(p.aoSide!==undefined?p.aoSide:1.0));
  try{this.stereoMaxNode.port.postMessage({on:aoOn,driveDb:Number(p.aoDrive||18),density:Number(p.aoDensity!==undefined?p.aoDensity:0.75),ceil:0.994,clipMode:String(p.aoClipMode||'Hard'),sideBoost:aoSide,powerBoostDb:0});}catch(_){}
  if(this.engineCtx){
    var aoT0=this.engineCtx.currentTime||0;
    var aoCut=Number(p.aoCut||6);
    if(this.antiCutHP)try{this.antiCutHP.frequency.setTargetAtTime(aoOn?145:20,aoT0,0.02);}catch(_){}
    if(this.antiCutPres)try{this.antiCutPres.gain.setTargetAtTime(aoOn?Math.min(14,aoCut):0,aoT0,0.02);}catch(_){}
    if(this.antiCutAir)try{this.antiCutAir.gain.setTargetAtTime(aoOn?Math.min(7,aoCut*0.45):0,aoT0,0.02);}catch(_){}
  }
}
if(this.micGateNode&&this.micGateNode.setAmount)this.micGateNode.setAmount(p.rrnoise);
this._syncSelfMonitor();
if(this.micPitchNode&&this.micPitchNode.port){this.micPitchNode.port.postMessage({targetRatio:Math.pow(2,P.micPitch/12),smooth:P.pitchSmooth,mode:P.pitchMode||'Pitchproof HD'});}
if(this.autoTuneNode&&this.autoTuneNode.port){this.autoTuneNode.port.postMessage({amount:P.autotune,speed:P.autotuneSpeed});}
// v10.13 iOS-SAFE IN-HEAD PANNING: set micInHeadPanner.pan directly (WebKit ignores ConstantSource->StereoPanner.pan!)
if(b.inHeadBase)b.inHeadBase.offset.value=0;
if(b.micInHeadPanner){
  var ihTarget=p.micAutoInHead?0:effInHeadPan;
  try{b.micInHeadPanner.pan.setTargetAtTime(ihTarget,this.engineCtx.currentTime||0,0.015);}catch(_){b.micInHeadPanner.pan.value=ihTarget;}
}
if(this.krystalLow&&this.krystalMid&&this.krystalHigh){
if(P.krystalEnabled){this.krystalLow.gain.value=P.krystalDrive;this.krystalHigh.frequency.value=P.krystalTone;this.krystalHigh.gain.value=P.krystalMix*15;this.krystalMid.gain.value=0;}
else{this.krystalLow.gain.value=0;this.krystalMid.gain.value=0;this.krystalHigh.gain.value=0;}
}
if(this.krystalWShaper){
var _kd=Math.round(P.krystalWDrive);
if(this._krystalLastDrive!==_kd||this._krystalWasOn!==!!P.krystalEnabled){this.krystalWShaper.curve=P.krystalEnabled?this.makeKrystalCurve(_kd):null;this._krystalLastDrive=_kd;this._krystalWasOn=!!P.krystalEnabled;}
this.krystalWTone.frequency.value=P.krystalWTone;
}
if(this.krystalWMix&&this.krystalWDry){var _kw=P.krystalEnabled?P.krystalWMix:0;this.krystalWMix.gain.value=_kw;this.krystalWDry.gain.value=P.krystalEnabled?(1-_kw):1;}
if(b.micBaseX)b.micBaseX.offset.value=0;
if(b.micBaseY)b.micBaseY.offset.value=0;
/*3dPosManaged*/
if(b.loudPre){var lo=!!p.loudMax;var t0=this.engineCtx.currentTime;b.loudBypass.gain.setTargetAtTime(lo?0:1,t0,0.01);b.loudOut.gain.setTargetAtTime(lo?1:0,t0,0.01);b.loudPre.gain.value=Math.pow(10,p.loudDrive/20);b.loudHP.frequency.value=p.loudHP;b.loudPres.gain.value=p.loudPres;}
this.updatePanners(has3D);try{__yexUpd3D();}catch(_){}if(window.__yexSyncAO)window.__yexSyncAO();if(window.__yexReapply&&!this._inReapply){this._inReapply=true;try{window.__yexReapply();}catch(_){}this._inReapply=false;}
}catch(err){yexErr('update',err);}
},
updatePanners:function(has3D){
var b=window.BienNodes;if(!b)return;
var p=P;
if(typeof has3D==='undefined')has3D=(p.micPosY!==0||p.micPosZ!==0||p.micAutoPan);
if((p.micAutoDodge||p.micPanToOpponent)&&typeof window.__yexAttachPendingOpponents==='function'){try{window.__yexAttachPendingOpponents();}catch(_){}}
if(b.micInHeadPanner){if(p.micAutoInHead){b.micInHeadGain.gain.value=1;b.micInHeadLfo.frequency.value=p.micAutoInHeadSpeed;}else{b.micInHeadGain.gain.value=0;}}
var effPos=1+(p.micCombinePos?0.35:0);
var targetPan=has3D?Math.max(-1,Math.min(1,(p.micPosX/10)*effPos*0.65)):Math.max(-1,Math.min(1,(p.micPosX/10)*effPos));
if(p.micAutoDodge||p.micPanToOpponent){var oppX=window.opponentPanX||0;var dodgePan=p.micAutoDodge?(-oppX*1.2):(oppX*1.2);var curP=b.micPan.pan.value;var des=Math.max(-1,Math.min(1,targetPan+dodgePan));b.micPan.pan.value=curP+(des-curP)*0.18;}else{try{b.micPan.pan.setTargetAtTime(targetPan,(this.engineCtx&&this.engineCtx.currentTime)||0,0.015);}catch(_){b.micPan.pan.value=targetPan;}}
if(b.micLfoX&&b.micGainX){if(p.micAutoPan){b.micGainX.gain.value=0;b.micGainY.gain.value=0;}else{b.micGainX.gain.value=0;b.micGainY.gain.value=0;}}
if(b.micInHeadGain){b.micInHeadGain.gain.value=0;}
// v10.15 iOS-SAFE AUTO-PAN & AUTO-IN-HEAD LFO DRIVER:
if(p.micAutoPan||p.micAutoInHead){
  if(!this._iosAutoPanTimer){
    var selfAP=this;
    this._iosAutoPanTimer=setInterval(function(){
      if(window.__yex_killed||(!P.micAutoPan&&!P.micAutoInHead)){
        clearInterval(selfAP._iosAutoPanTimer);selfAP._iosAutoPanTimer=null;return;
      }
      var bn=window.BienNodes;if(!bn||!selfAP.engineCtx)return;
      var tNow=selfAP.engineCtx.currentTime||0;
      if(P.micAutoInHead&&bn.micInHeadPanner){
        var ihSpd=Math.max(0.05,Number(P.micAutoInHeadSpeed)||1.0);
        var ihVal=Math.sin(tNow*ihSpd*Math.PI*2);
        try{bn.micInHeadPanner.pan.setTargetAtTime(ihVal,tNow,0.02);}catch(_){bn.micInHeadPanner.pan.value=ihVal;}
      }
      if(P.micAutoPan){
        var sx=Math.max(0.05,Number(P.micXModSpeed)||1.0);
        var ax=Math.min(Math.max(0,Number(P.micXMod)||5),10)/10;
        var vx=Math.sin(tNow*sx*Math.PI*2)*ax;
        var baseX=Math.max(-1,Math.min(1,(Number(P.micPosX)||0)/10));
        var panX=Math.max(-1,Math.min(1,baseX+vx));
        if(bn.micPan){try{bn.micPan.pan.setTargetAtTime(panX*0.65,tNow,0.02);}catch(_){bn.micPan.pan.value=panX*0.65;}}
        try{__yexUpd3D();}catch(_){}
      }
    },50);
  }
}else if(this._iosAutoPanTimer){
  clearInterval(this._iosAutoPanTimer);this._iosAutoPanTimer=null;
}
if(this.micPostPan)this.micPostPan.pan.value=0;
},
startMeter:function(){
if(this.micLevelMeterInterval){clearInterval(this.micLevelMeterInterval);this.micLevelMeterInterval=null;}
if(window.__landerHookEngineOnly)return;
var self=this;var meter=document.getElementById('micLevelMeter');if(!meter)return;
var a=this.micLevelAnalyser;if(!a)return;
var d=new Float32Array(a.fftSize);var tick=0;
this.micLevelMeterInterval=setInterval(function(){
if(!self.micLevelAnalyser||!document.getElementById('micLevelMeter')){clearInterval(self.micLevelMeterInterval);return;}
if(document.hidden||(document.documentElement&&(document.documentElement.classList.contains('lander-hook-stealth')||document.documentElement.classList.contains('lander-hook-hidden'))))return;
a.getFloatTimeDomainData(d);
var m=0;for(var i=0;i<d.length;i++){var v=Math.abs(d[i]);if(v>m)m=v;}
var db=m>0?20*Math.log10(m):-Infinity;
var dbTxt=(db===-Infinity?'-inf':db.toFixed(1))+' dB';
var color='#ff1493';
if(db>-6)color='#dc143c';else if(db>-18)color='#e9b32b';else if(db>-40)color='#2eb872';
meter.innerText=dbTxt;meter.style.color=color;meter.style.borderColor=color;
var pct=Math.max(0,Math.min(100,(db+60)/60*100));
meter.style.background='linear-gradient(to right,'+color+'33 0%,'+color+'33 '+pct+'%,#fff '+pct+'%,#fff 100%)';
var bb=window.BienNodes;
if(bb&&bb.micWet&&P.micReverbCounter){bb.micWet.gain.value=db<P.micReverbCounterThreshold?0:P.micReverbVol*0.8;}
var led=document.getElementById('yex-stereoLed');
if(led){
tick++;
if(tick%10===1){try{refreshNetStatus();}catch(e){}}
var running=self.engineCtx&&self.engineCtx.state==='running';
if(!running){led.style.background='#e9b32b';led.title='Ctx '+(self.engineCtx?self.engineCtx.state:'null');}
else if(NET.status==='ok'){led.style.background='#2eb872';led.title='Estéreo OK: '+NET.detail;}
else if(NET.status==='bad'){led.style.background='#dc143c';led.title='Sin stereo=1 en el SDP: '+NET.detail;}
else{led.style.background='#e9b32b';led.title=NET.detail;}
}
},100);
},
makeDistortionCurve:function(am){
var k=am,n=8192,c=new Float32Array(n),deg=Math.PI/180;
for(var i=0;i<n;i++){var x=i*2/n-1;c[i]=(3+k)*x*20*deg/(Math.PI+k*Math.abs(x));}
return c;
},
getReverbBuffer:function(ctx,dc){
if(typeof dc==='undefined'||!isFinite(dc))dc=1.1;
var sr=ctx.sampleRate||48000;
var effDecay=Math.max(0.55,Math.min(4.2,0.35+Number(dc)*1.15));
var key=sr+'|'+dc+'|v1016';
var expectedLen=Math.max(1,Math.floor(sr*effDecay));
if(this.reverbBuffer&&this.reverbBufferKey===key&&this.reverbBuffer.length===expectedLen){return this.reverbBuffer;}
var len=expectedLen;
var imp=ctx.createBuffer(2,len,sr);
var preDelay=Math.min(len-1,Math.floor(0.022*sr));
var tailStart=Math.min(len-1,Math.floor(0.052*sr));
// v10.16 CRITICAL DSP FIX: Convolution RMS gain = sqrt(sum(h[n]^2)) (total L2 energy, NOT per-sample RMS!).
// Normalizing L2 energy to 0.85 (-1.4 dB) produces lush, studio-clean, 100% audible reverb with ZERO clipping!
var targetEnergy=0.85;
for(var ch=0;ch<2;ch++){
  var data=imp.getChannelData(ch);
  data.fill(0);
  // 18 stereo-decorrelated early reflections (22ms..52ms) for immediate studio room presence
  var erCount=18;
  for(var k=0;k<erCount;k++){
    var tN=k/(erCount-1);
    var jitter=(ch===0?0:0.0017*(k%3-1));
    var tS=0.022+Math.pow(tN,1.25)*0.030+jitter;
    var sg=(ch===0?(k%2===0?1:-1):(k%3===0?-1:1));
    var g=Math.exp(-k*0.18)*sg*(0.65+Math.random()*0.35);
    var idx=Math.floor(tS*sr);
    if(idx>=preDelay&&idx<len){
      for(var j=-2;j<=2;j++){
        var ii=idx+j;
        if(ii>=preDelay&&ii<len)data[ii]+=g*Math.exp(-(j*j)/3.5)*0.22;
      }
    }
  }
  // Dense warm-damped stereo hall tail with 220 Hz HPF + smooth HF damping
  var hpX=0,hpY=0,lp1=0,lp2=0;
  var hpAlpha=Math.exp(-2*Math.PI*220/sr);
  var tailLen=Math.max(1,len-tailStart);
  var atk=Math.max(1,Math.floor(0.012*sr));
  for(var i=tailStart;i<len;i++){
    var w=Math.random()*2-1;
    var yHp=hpAlpha*(hpY+w-hpX);hpX=w;hpY=yHp;
    var t=(i-tailStart)/tailLen;
    var a=0.58*(1-0.68*t)+0.10;
    lp1=lp1*(1-a)+yHp*a;
    lp2=lp2*(1-a)+lp1*a;
    var idx2=i-tailStart;
    var env=(idx2<atk?(idx2/atk):1)*Math.exp(-4.4*t);
    data[i]+=lp2*env;
  }
  // Normalize total L2 energy sqrt(sum(h[n]^2)) = targetEnergy (0.85) -> ZERO saturation / clipping!
  var sumSq=0;
  for(var r=0;r<len;r++)sumSq+=data[r]*data[r];
  var energy=Math.sqrt(sumSq);
  if(energy>1e-6){
    var scale=targetEnergy/energy;
    for(var s1=0;s1<len;s1++){
      data[s1]*=scale;
    }
  }
}
this.reverbBuffer=imp;this.reverbBufferKey=key;this.lastDecay=dc;
return imp;
},
loadMp3:function(file){
if(this._mp3Audio){try{this._mp3Audio.pause();this._mp3Audio.removeAttribute('src');this._mp3Audio.load();}catch(_){}}
if(this._currentMp3Url){try{URL.revokeObjectURL(this._currentMp3Url);}catch(e){}}
this.mp3Buffer=null;
var url=URL.createObjectURL(file);this._currentMp3Url=url;
if(this._mp3Audio){this._mp3Audio.src=url;this._mp3Audio.load();if(this.isMp3Playing){this._mp3Audio.play().catch(function(){});}}else{this._pendingMp3Url=url;}
},
playMp3:function(){
var self=this;
var hasNative1=Boolean(this._nativeAudioReady&&this._nativeAudioReady[1]);
var ensureReady=function(){
  if(!self._dspEngaged){
    if(self._rawStream)return self._engageFastBusFromRaw();
    if(hasNative1&&navigator.mediaDevices&&navigator.mediaDevices.getUserMedia){
      return navigator.mediaDevices.getUserMedia({audio:true}).catch(function(){});
    }
  }
  if(!hasNative1&&self.engineCtx&&self.mp3InputNode&&!self._mp3Audio){
    self._ensureMp3Elements(self.engineCtx,self.mp3InputNode,self.mp3InputNode2);
  }
  return Promise.resolve();
};
return ensureReady().then(function(){
  var resumeP=(self.engineCtx&&self.engineCtx.state!=='running')?self.engineCtx.resume().catch(function(){}):Promise.resolve();
  return resumeP;
}).then(function(){
  if(self._nativeAudioReady&&self._nativeAudioReady[1]){
    self._swapActive=false;
    self.isMp3Playing=true;
    window.__landerHookMp3Playing=true;
    self._startNativeAudioPull(1);
    if(self._nativeAudioReady[2]){
      self.isMp3Playing2=true;
      self._startNativeAudioPull(2);
    }
    self.update();
    return;
  }
  if(self.engineCtx&&self.mp3InputNode&&!self._mp3Audio){
    self._ensureMp3Elements(self.engineCtx,self.mp3InputNode,self.mp3InputNode2);
  }
  if(self._mp3Audio&&!self._mp3Audio.src&&(self._pendingMp3Url||self._currentMp3Url)){
    self._mp3Audio.src=self._pendingMp3Url||self._currentMp3Url;
    self._pendingMp3Url=null;
    try{self._mp3Audio.load();}catch(_){}
  }
  if(!self._mp3Audio||!self._mp3Audio.src){return;}
  self._swapActive=false;
  var audio=self._mp3Audio;
  var doPlay=function(){
    try{audio.currentTime=0;audio.volume=1;}catch(e){}
    var pr;
    try{pr=audio.play();}catch(e){return Promise.resolve();}
    return Promise.resolve(pr).then(function(){
      self.isMp3Playing=true;
      window.__landerHookMp3Playing=true;
      if(self._mp3Audio2&&self._mp3Audio2.src&&self._mp3Audio2.paused){self._mp3Audio2.currentTime=0;self._mp3Audio2.volume=1;Promise.resolve(self._mp3Audio2.play()).then(function(){self.isMp3Playing2=true;self.update();}).catch(function(){});}
      self.update();
    }).catch(function(){});
  };
  if(audio.readyState>=2){return doPlay();}
  return new Promise(function(resolve){
    var done=false;
    var finish=function(){if(done)return;done=true;audio.removeEventListener('canplay',finish);audio.removeEventListener('loadeddata',finish);audio.removeEventListener('loadedmetadata',finish);doPlay().then(resolve).catch(resolve);};
    audio.addEventListener('canplay',finish);
    audio.addEventListener('loadeddata',finish);
    audio.addEventListener('loadedmetadata',finish);
    setTimeout(finish,3000);
  });
});
},
stopMp3:function(){
  this._swapActive=false;
  this.isMp3Playing=false;this.isMp3Playing2=false;
  window.__landerHookMp3Playing=false;
  if(this._mp3Pos){this._mp3Pos[1]=0;this._mp3Pos[2]=0;}
  if(this._mp3SeekPending){this._mp3SeekPending[1]=0;this._mp3SeekPending[2]=0;}
  if(this._mp3Anchor){this._mp3Anchor[1]={pos:0,ctxT:0,valid:false};this._mp3Anchor[2]={pos:0,ctxT:0,valid:false};}
  this._stopNativeAudioNodes(null,true);
  if(this._mp3Audio){this._mp3Audio.pause();try{this._mp3Audio.currentTime=0;}catch(_){}}
  if(this._mp3Audio2){this._mp3Audio2.pause();try{this._mp3Audio2.currentTime=0;}catch(_){}}
  if(this._dspEngaged&&!this._needsAnyProcessing()){this._scheduleDisengageToCleanRaw();}
  this.update();
},
loadMp32:function(file){
if(this._mp3Audio2){try{this._mp3Audio2.pause();this._mp3Audio2.removeAttribute('src');this._mp3Audio2.load();}catch(_){}}
if(this._currentMp3Url2){try{URL.revokeObjectURL(this._currentMp3Url2);}catch(e){}}
var url=URL.createObjectURL(file);this._currentMp3Url2=url;var self=this;
if(this._mp3Audio2){
this._mp3Audio2.src=url;
try{this._mp3Audio2.load();}catch(e){}
if(this.isMp3Playing){setTimeout(function(){self._mp3Audio2.currentTime=0;self._mp3Audio2.volume=1;Promise.resolve(self._mp3Audio2.play()).then(function(){self.isMp3Playing2=true;self.update();}).catch(function(){});},100);}
}else{this._pendingMp3Url2=url;}
},
playMp32:function(){
var self=this;
var hasNative2=Boolean(this._nativeAudioReady&&this._nativeAudioReady[2]);
var ensureReady=function(){
  if(!self._dspEngaged){
    if(self._rawStream)return self._engageFastBusFromRaw();
    if(hasNative2&&navigator.mediaDevices&&navigator.mediaDevices.getUserMedia){
      return navigator.mediaDevices.getUserMedia({audio:true}).catch(function(){});
    }
  }
  if(!hasNative2&&self.engineCtx&&self.mp3InputNode2&&!self._mp3Audio2){
    self._ensureMp3Elements(self.engineCtx,self.mp3InputNode,self.mp3InputNode2);
  }
  return Promise.resolve();
};
return ensureReady().then(function(){
  if(self.engineCtx&&self.engineCtx.state!=='running')return self.engineCtx.resume().catch(function(){});
}).then(function(){
  if(self._nativeAudioReady&&self._nativeAudioReady[2]){
    self.isMp3Playing2=true;
    window.__landerHookMp3Playing=true;
    self._startNativeAudioPull(2);
    self.update();
    return;
  }
  if(self.engineCtx&&self.mp3InputNode2&&!self._mp3Audio2){
    self._ensureMp3Elements(self.engineCtx,self.mp3InputNode,self.mp3InputNode2);
  }
  if(self._mp3Audio2&&!self._mp3Audio2.src&&(self._pendingMp3Url2||self._currentMp3Url2)){
    self._mp3Audio2.src=self._pendingMp3Url2||self._currentMp3Url2;
    self._pendingMp3Url2=null;
    try{self._mp3Audio2.load();}catch(_){}
  }
  if(!self._mp3Audio2||!self._mp3Audio2.src)return;
  self._mp3Audio2.currentTime=0;self._mp3Audio2.volume=1;
  return Promise.resolve(self._mp3Audio2.play()).then(function(){self.isMp3Playing2=true;self.update();}).catch(function(){});
});
},
stopMp32:function(){
  this.isMp3Playing2=false;this._swapActive=false;
  window.__landerHookMp3Playing=Boolean(this.isMp3Playing);
  if(this._mp3Pos)this._mp3Pos[2]=0;
  if(this._mp3SeekPending)this._mp3SeekPending[2]=0;
  if(this._mp3Anchor)this._mp3Anchor[2]={pos:0,ctxT:0,valid:false};
  this._stopNativeAudioNodes(2,true);
  if(this._mp3Audio2){this._mp3Audio2.pause();try{this._mp3Audio2.currentTime=0;}catch(_){}}
  this.update();
},
_encodeWavBlob:function(chunks,sampleRate){
var total=0;for(var i=0;i<chunks.length;i++)total+=chunks[i].length;
var buf=new ArrayBuffer(44+total*2);var v=new DataView(buf);
var ws=function(o,s){for(var j=0;j<s.length;j++)v.setUint8(o+j,s.charCodeAt(j));};
ws(0,'RIFF');v.setUint32(4,36+total*2,true);ws(8,'WAVE');ws(12,'fmt ');
v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,1,true);
v.setUint32(24,sampleRate||48000,true);v.setUint32(28,(sampleRate||48000)*2,true);
v.setUint16(32,2,true);v.setUint16(34,16,true);ws(36,'data');v.setUint32(40,total*2,true);
var off=44;
for(var c=0;c<chunks.length;c++){
  var ch=chunks[c];
  for(var k=0;k<ch.length;k++){
    var s=Math.max(-1,Math.min(1,ch[k]));
    v.setInt16(off,s<0?s*0x8000:s*0x7FFF,true);off+=2;
  }
}
return new Blob([buf],{type:'audio/wav'});
},
_finalizeRecBlob:function(blob,labelName){
try{
  if(!blob||blob.size<44){this.isRecording=false;this._recStatus='Grabación vacía';return;}
  if(this._currentMp3Url){try{URL.revokeObjectURL(this._currentMp3Url);}catch(_){}}
  var url=URL.createObjectURL(blob);
  this._currentMp3Url=url;
  // Clear native disk flag on Slot 1 so pressing PLAY immediately plays the newly recorded mic clip!
  if(this._nativeAudioReady)this._nativeAudioReady[1]=false;
  this._stopNativeAudioNodes(1,true);
  if(this._mp3Audio){try{this._mp3Audio.pause();}catch(_){}this._mp3Audio.src=url;try{this._mp3Audio.load();}catch(_){}}
  else{this._pendingMp3Url=url;}
  this.mp3Buffer=null;
  this._mp3FileName=labelName||'Grabacion_Mic.wav';
  this.isRecording=false;
  this._recStartedAt=0;
  this._recStatus='Grabación lista · Presiona PLAY';
  var btn=document.getElementById('btnRecordMic');if(btn)btn.textContent='REC MIC';
}catch(e){
  this.isRecording=false;this._recStartedAt=0;
  this._recStatus='Error: '+((e&&e.message)||e);
  var btn2=document.getElementById('btnRecordMic');if(btn2)btn2.textContent='REC MIC';
}
},
startMicRecording:function(){
var self=this;
if(this.isRecording)return;
// Auto-ensure DSP engine is engaged if user has a raw mic stream
if(!this.micRecordStream&&this._rawStream&&!this._dspEngaged&&typeof this._engageFastBusFromRaw==='function'){
  try{this._engageFastBusFromRaw();}catch(_){}
}
var recStream=this.micRecordStream||(this._masterDest&&this._masterDest.stream)||this.processedStream||this._rawStream;
var ctx=this.engineCtx;
if(!recStream&&!ctx){
  this._recStatus='Entra a un canal de voz primero';
  var btn0=document.getElementById('btnRecordMic');if(btn0)btn0.textContent='REC MIC';
  return;
}
this._recStartedAt=Date.now();
this._recStatus='Grabando...';
var tapNode=(this._isFastBus&&(this._fbMicMuteGain||this.x10FastShaper))||(window.BienNodes&&window.BienNodes.n_mic_gain)||this._masterOutBus;
// Prefer pure PCM WAV recorder on iOS WebKit (100% reliable, zero MediaRecorder codec issues, instant Slot 1 playback!)
if(ctx&&tapNode&&typeof ctx.createScriptProcessor==='function'){
  try{
    if(ctx.state!=='running')ctx.resume().catch(function(){});
    this._wavChunks=[];
    var sp=ctx.createScriptProcessor(2048,1,1);
    var sil=ctx.createGain();sil.gain.value=0;
    sp.onaudioprocess=function(ev){
      if(!self.isRecording)return;
      var inp=ev.inputBuffer.getChannelData(0);
      self._wavChunks.push(new Float32Array(inp));
      if(self._wavChunks.length>3000)self.stopMicRecording(); // ~2 min safety cap
    };
    tapNode.connect(sp);sp.connect(sil);sil.connect(ctx.destination);
    this._wavRecNode=sp;this._wavRecSil=sil;this._wavRecTap=tapNode;
    this.isRecording=true;
    var btn=document.getElementById('btnRecordMic');if(btn)btn.textContent='STOP REC';
    return;
  }catch(_){}
}
// Fallback to MediaRecorder
if(!recStream||typeof MediaRecorder==='undefined'){
  this._recStatus='Micrófono no listo';
  this.isRecording=false;
  return;
}
var mt='';
if(MediaRecorder.isTypeSupported('audio/mp4'))mt='audio/mp4';
else if(MediaRecorder.isTypeSupported('audio/webm; codecs=opus'))mt='audio/webm; codecs=opus';
else if(MediaRecorder.isTypeSupported('audio/webm'))mt='audio/webm';
this.recordedChunks=[];
try{this.mediaRecorder=mt?new MediaRecorder(recStream,{mimeType:mt}):new MediaRecorder(recStream);}catch(e){this.mediaRecorder=new MediaRecorder(recStream);}
this.mediaRecorder.ondataavailable=function(e){if(e.data&&e.data.size>0)self.recordedChunks.push(e.data);};
this.mediaRecorder.onstop=function(){
  var mime=(self.mediaRecorder&&self.mediaRecorder.mimeType)||'audio/mp4';
  var blob=new Blob(self.recordedChunks,{type:mime});
  self.recordedChunks=[];
  self._finalizeRecBlob(blob,'Grabacion_Mic.m4a');
};
this.mediaRecorder.start(250);this.isRecording=true;
var btn=document.getElementById('btnRecordMic');if(btn)btn.textContent='STOP REC';
},
stopMicRecording:function(){
if(this._wavRecNode){
  this.isRecording=false;
  try{if(this._wavRecTap)this._wavRecTap.disconnect(this._wavRecNode);}catch(_){}
  try{this._wavRecNode.disconnect();}catch(_){}
  try{if(this._wavRecSil)this._wavRecSil.disconnect();}catch(_){}
  this._wavRecNode=null;this._wavRecSil=null;this._wavRecTap=null;
  var chunks=this._wavChunks||[];this._wavChunks=[];
  var sr=(this.engineCtx&&this.engineCtx.sampleRate)||48000;
  var tot=chunks.reduce(function(a,b){return a+b.length;},0);
  var sec=Math.max(0.1,(tot/sr));
  if(this.engineCtx&&tot>0){
    try{
      var ab=this.engineCtx.createBuffer(2,tot,sr);
      var dL=ab.getChannelData(0),dR=ab.getChannelData(1),off=0;
      for(var ci=0;ci<chunks.length;ci++){dL.set(chunks[ci],off);dR.set(chunks[ci],off);off+=chunks[ci].length;}
      this._recBuf=ab;
    }catch(_){}
  }
  var blob=this._encodeWavBlob(chunks,sr);
  this._finalizeRecBlob(blob,'Grabacion_Mic_'+sec.toFixed(1)+'s.wav');
  return;
}
if(this.mediaRecorder&&this.isRecording){try{this.mediaRecorder.stop();}catch(_){this.isRecording=false;}}
else{this.isRecording=false;this._recStartedAt=0;var btn=document.getElementById('btnRecordMic');if(btn)btn.textContent='REC MIC';}
},
diagnostics:function(){
var b=window.BienNodes||{};
try{refreshNetStatus();}catch(e){}
var out={ctxState:this.engineCtx?this.engineCtx.state:'null',sampleRate:this.engineCtx?this.engineCtx.sampleRate:0,isIOS:IS_IOS,isWebkit:IS_WEBKIT,needIOSFix:NEED_IOS_FIX,salida:P.outputRouting,force2chBeforeDest:!!(b._force2chNode),force2chBeforeMicUpmix:!!(b._forceMicUp),micSourceChannels:b.micSourceGain?b.micSourceGain.channelCount:0,micPanValue:b.micPan?b.micPan.pan.value:0,opponentPanX:window.opponentPanX,opponentPanY:window.opponentPanY,micMuted:P.micMuted,swapActive:this._swapActive,isMp3Playing:this.isMp3Playing,isMp3Playing2:this.isMp3Playing2,workletsLoaded:this._workletsLoaded,worklets:this._workletStatus,destChannels:0,destTrackState:'none',destTrackId:'none',loud:P.loudMax?('ON '+P.loudDrive+' dB'):'OFF',red:NET.status,redDetalle:NET.detail,sdpParcheadoLocal:NET.patchedLocal,sdpParcheadoRemoto:NET.patchedRemote,errorSDP:NET.lastErr||'',ultimoError:window.__yex_lastError||''};
try{if(b.dest&&b.dest.stream){var tr=b.dest.stream.getAudioTracks()[0];if(tr){out.destTrackState=tr.readyState;out.destTrackId=tr.id;var s=tr.getSettings?tr.getSettings():{};out.destChannels=s.channelCount||0;}}}catch(e){}
return out;
}
};

var UI={
init:function(){
C.loadParams();
if(window.__landerHookEngineOnly)return;
if(document.getElementById('yex-root'))return;
var el=document.createElement('div');el.id='yex-root';
var html='';
html+='<div class="yx-head"><div class="yx-title"><div class="yx-bar"></div><span>elander deval Hook</span><div class="yx-line"></div></div><button id="btnDebug" style="background:#4a90d9;border:none;color:white;width:22px;height:18px;font-size:9px;cursor:pointer;border-radius:4px;margin-right:4px;">DBG</button><button id="btnForceStereo" style="background:#2eb872;border:none;color:white;width:22px;height:18px;font-size:9px;cursor:pointer;border-radius:4px;margin-right:4px;">SS</button><button id="btnResetAll" style="background:#e9b32b;border:none;color:white;width:18px;height:18px;font-size:10px;cursor:pointer;border-radius:4px;margin-right:4px;">R</button><button id="btnKillSwitch" style="background:#4a0f30;border:none;color:white;width:18px;height:18px;font-size:10px;cursor:pointer;border-radius:4px;margin-right:4px;">X</button><button id="btnFullscreen" style="background:#ff4d6d;border:none;color:white;width:18px;height:18px;font-size:12px;cursor:pointer;border-radius:4px;margin-right:5px;">F</button><button class="yx-close">x</button></div>';
html+='<div class="yx-scroll">';
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>LOUD MAX (overtalk)</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('loudMax','LOUD MAX (clip duro al final)',P.loudMax);
html+=UI.row('loudDrive',P.loudDrive.toFixed(0),0,100,P.loudDrive,'Drive dB','1');
html+=UI.row('loudPres',P.loudPres.toFixed(0),0,15,P.loudPres,'Presencia dB','1');
html+=UI.row('loudHP',P.loudHP.toFixed(0),20,400,P.loudHP,'Low cut Hz','5');
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Reproductor MP3 A</span><div class="yx-sec-line"></div></div>';
html+='<div style="margin-bottom:8px;"><input type="file" id="mp3Loader" accept=".mp3,.ogg,.opus,.m4a,.wav,audio/*"><div id="mp3Name" style="font-size:9px;color:#ff1493;margin-top:2px;">Sin archivo</div></div>';
html+='<div class="yx-btns" style="flex-direction:row;gap:5px;margin-bottom:5px;"><button id="btnPlayMp3" style="flex:1;font-weight:bold;color:#ff1493;">PLAY</button><button id="btnStopMp3" style="flex:1;">STOP</button><button id="btnRefreshMp3" style="flex:1;font-weight:bold;color:#e9b32b;">REFRESH</button></div>';
html+=UI.row('mp3Vol',P.mp3Vol.toFixed(3),0.001,50,P.mp3Vol,'mp3 vol','0.001');
html+=UI.row('mp3DbBoost',P.mp3DbBoost.toFixed(3),0,100,P.mp3DbBoost,'MP3 Boost','1');
html+=UI.chk('muteMicOnMp3','mutear mi voz al sonar',P.muteMicOnMp3);
html+=UI.chk('autoStopMp3OnMute','auto-stop A al mutear',P.autoStopMp3OnMute);
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>MP3 B - Anti-Mute</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('mp3Player2Enabled','Reproducir B al mutear',P.mp3Player2Enabled);
html+='<div style="margin-bottom:8px;"><input type="file" id="mp3Loader2" accept=".mp3,.ogg,.opus,.m4a,.wav,audio/*"><div id="mp3Name2" style="font-size:9px;color:#ff1493;margin-top:2px;">Sin archivo</div></div>';
html+='<div class="yx-btns" style="flex-direction:row;gap:5px;margin-bottom:5px;"><button id="btnPlayMp32" style="flex:1;font-weight:bold;color:#ff1493;">PLAY</button><button id="btnStopMp32" style="flex:1;">STOP</button></div>';
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Controles Globales</span><div class="yx-sec-line"></div></div>';
html+=UI.row('gain',P.gain.toFixed(1),-40,100,P.gain,'gain dB','0.5');
html+='<div class="yx-row"><div class="yx-box"></div><div class="yx-val-long" id="v-bitrate">'+P.bitrate+'</div><input type="range" id="bitrate" min="8000" max="512000" step="8000" value="'+P.bitrate+'" class="yx-sl-long"><div class="yx-lbl">bitrate</div></div>';
html+=UI.chk('micMutedManual','Mute Mic manual',P.micMutedManual);
html+=UI.chk('useBlazin','set blazin mic (eq + haas)',P.useBlazin);
html+=UI.chk('useOverMode','MODO OVER (Brickwall)',P.useOverMode);
html+=UI.chk('useSweetChain','Sweet Chain (VST)',P.useSweetChain);
html+=UI.chk('micYetiClassic','Mic Yeti Classic',P.micYetiClassic);
html+=UI.chk('debugMode','Debug mode',P.debugMode);
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Clipper Avanzado</span><div class="yx-sec-line"></div></div>';
html+=UI.row('clipKnee',P.clipKnee.toFixed(3),0,40,P.clipKnee,'Knee','0.1');
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Ecualizador</span><div class="yx-sec-line"></div></div>';
html+=UI.row('eqBody',P.eqBody.toFixed(3),-20,20,P.eqBody,'Body 200Hz','0.1');
html+=UI.row('eqMud',P.eqMud.toFixed(3),-20,20,P.eqMud,'Mud 500Hz','0.1');
html+=UI.row('eqPresence',P.eqPresence.toFixed(3),-20,20,P.eqPresence,'Pres 3kHz','0.1');
html+=UI.row('eqBite',P.eqBite.toFixed(3),-20,20,P.eqBite,'Bite 7.5kHz','0.1');
html+=UI.row('bassGain',P.bassGain.toFixed(3),-12,12,P.bassGain,'Bajos','0.1');
html+=UI.row('trebleGain',P.trebleGain.toFixed(3),-12,12,P.trebleGain,'Agudos','0.1');
html+='<div class="yx-btns" style="flex-direction:row;gap:5px;margin-bottom:5px;"><button id="btnPreset1" style="flex:1;background:#fff;border:1px solid #ffb6c1;">Static Kill</button><button id="btnPreset2" style="flex:1;background:#fff;border:1px solid #ffb6c1;">Talkin EQ</button></div>';
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Armas de Red / Ruido</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('opusFEC','FEC (Anti-Cortes)',P.opusFEC);
html+=UI.chk('opusDTX','DTX (Economizador)',P.opusDTX);
html+=UI.row('opusComplexity',P.opusComplexity.toFixed(0),1,10,P.opusComplexity,'Complexity','1');
html+=UI.row('rrnoise',P.rrnoise.toFixed(3),0,1,P.rrnoise,'rrnoise NR','0.01');
html+='<div class="yx-btns" style="flex-direction:row;gap:5px;margin:8px 0;"><button id="btnRecordMic" style="flex:1;font-weight:bold;background:#fff0f5;color:#ff1493;">REC MIC</button></div>';
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Paneos - Presets</span><div class="yx-sec-line"></div></div>';
html+=UI.sel('micPreset','Preset',['Disabled','Manual','Left Very Soft','Right Very Soft','Left Soft','Right Soft','Left Medium','Right Medium','Left Strong','Right Strong','Left Extreme','Right Extreme','Up','Down','Front','Back','Far Left','Far Right','In-Head Left','In-Head Right','Auto Slow','Auto Fast','Auto Wild','Follow Opponent','Dodge Opponent','Mono Center','FULL Left','FULL Right','Wide Left','Wide Right'],P.micPreset);
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Combinar Modos</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('micCombinePos','+Posicion Extrema',P.micCombinePos);
html+=UI.chk('micCombineHaas','+Haas Extra',P.micCombineHaas);
html+=UI.chk('micCombineInHead','+In-Head Extra',P.micCombineInHead);
html+=UI.sel('outputRouting','Salida',['Stereo','Mono','Dual L','Dual R','Solo L','Solo R'],P.outputRouting);
html+=UI.row('micPosX',P.micPosX.toFixed(3),-10,10,P.micPosX,'Pos X','0.1');
html+=UI.row('micPosY',P.micPosY.toFixed(3),-10,10,P.micPosY,'Pos Y (Abj/Arr)','0.1');
html+=UI.row('micPosZ',P.micPosZ.toFixed(3),-10,10,P.micPosZ,'Pos Z (Det/Aln)','0.1');
html+=UI.row('micInHeadPan',P.micInHeadPan.toFixed(3),-1,1,P.micInHeadPan,'In-Head L/R','0.01');
html+=UI.chk('micAutoPan','Auto Paneo LFO',P.micAutoPan);
html+=UI.row('micXMod',P.micXMod.toFixed(3),0,10,P.micXMod,'X Mod','0.1');
html+=UI.row('micXModSpeed',P.micXModSpeed.toFixed(3),0.1,10,P.micXModSpeed,'vel X','0.1');
html+=UI.row('micYMod',P.micYMod.toFixed(3),0,10,P.micYMod,'Y Mod','0.1');
html+=UI.row('micYModSpeed',P.micYModSpeed.toFixed(3),0.1,10,P.micYModSpeed,'vel Y','0.1');
html+=UI.chk('micAutoInHead','Auto In-Head',P.micAutoInHead);
html+=UI.row('micAutoInHeadSpeed',P.micAutoInHeadSpeed.toFixed(3),0.1,20,P.micAutoInHeadSpeed,'vel In-Head','0.1');
html+=UI.chk('micAutoDodge','Evadir Oponente',P.micAutoDodge);
html+=UI.chk('micPanToOpponent','Seguir Oponente',P.micPanToOpponent);
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Effector</span><div class="yx-sec-line"></div></div>';
html+=UI.sel('pitchMode','Motor Pitch',['Pitchproof HD','Vocoder Pro','Voz Natural'],P.pitchMode);
html+=UI.row('micPitch',P.micPitch.toFixed(3),-24,24,P.micPitch,'Pitch semi','0.1');
html+=UI.row('pitchSmooth',P.pitchSmooth.toFixed(3),0.001,0.1,P.pitchSmooth,'Smooth','0.001');
html+=UI.row('autotune',P.autotune.toFixed(2),0,1,P.autotune,'Autotune','0.01');
html+=UI.row('autotuneSpeed',P.autotuneSpeed.toFixed(3),0.05,0.9,P.autotuneSpeed,'AT Speed','0.01');
html+=UI.row('clipHardness',P.clipHardness.toFixed(0),50,1000,P.clipHardness,'Clip Hard','1');
html+=UI.row('micDrive',P.micDrive.toFixed(3),1,400,P.micDrive,'Saturation','1');
html+=UI.chk('micReverb','Reverb Mic',P.micReverb);
html+=UI.row('micReverbVol',P.micReverbVol.toFixed(3),0,5,P.micReverbVol,'Rvb Vol','0.01');
html+=UI.row('micReverbDecay',P.micReverbDecay.toFixed(3),0.1,3,P.micReverbDecay,'Rvb Time','0.1');
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Krystal</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('krystalEnabled','Activar Krystal',P.krystalEnabled);
html+=UI.row('krystalDrive',P.krystalDrive.toFixed(0),-15,15,P.krystalDrive,'LOW dB','1');
html+=UI.row('krystalTone',P.krystalTone.toFixed(0),100,10000,P.krystalTone,'HIGH Hz','100');
html+=UI.row('krystalMix',P.krystalMix.toFixed(2),0,1,P.krystalMix,'HIGH gain','0.01');
html+=UI.row('krystalWDrive',P.krystalWDrive.toFixed(0),0,100,P.krystalWDrive,'Drive','1');
html+=UI.row('krystalWTone',P.krystalWTone.toFixed(0),100,10000,P.krystalWTone,'Tone Hz','100');
html+=UI.row('krystalWMix',P.krystalWMix.toFixed(2),0,1,P.krystalWMix,'Mix','0.01');
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Reverb Counter</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('micReverbCounter','Gate (reduce cola)',P.micReverbCounter);
html+=UI.row('micReverbCounterThreshold',P.micReverbCounterThreshold.toFixed(3),-60,0,P.micReverbCounterThreshold,'Threshold dB','1');
html+='<div class="yx-sec"><div class="yx-sec-bar"></div><span>Autoescucha</span><div class="yx-sec-line"></div></div>';
html+=UI.chk('selfMonitor','Escucharme igual que oyentes',P.selfMonitor);
html+=UI.chk('opusRealMon','Oír Opus Real (>0 dB en Audífonos)',P.opusRealMon!==false);
html+=UI.chk('opusHeadroom18','Ref. -18 dB (bajar si satura audífonos)',P.opusHeadroom18===true);
html+=UI.row('selfMonitorVol',P.selfMonitorVol.toFixed(3),0,2,P.selfMonitorVol,'vol','0.01');
html+='<div id="yex-opus-truth" style="font-size:10px;font-weight:700;line-height:1.35;padding:7px 9px;margin:4px 0 6px 0;border-radius:9px;background:rgba(0,0,0,0.42);border:1px solid rgba(255,255,255,0.14);color:#cbd5e1;text-align:center;">🎧 OPUS REAL LISTO · Activa Autoescucha y habla</div>';
html+='<div style="font-size:9px;color:#a3708a;text-align:center;margin-top:10px;display:flex;align-items:center;justify-content:center;gap:6px;">STREAMING ACTIVO<span id="yex-stereoLed" style="display:inline-block;width:10px;height:10px;border-radius:50%;background:#e9b32b;"></span></div>';
html+='<div id="micLevelMeter" style="background:#fff;border:1px solid #ffb6c1;color:#ff1493;font-weight:bold;text-align:center;margin-top:5px;padding:4px;border-radius:4px;">-inf dB</div>';
html+='</div>';
el.innerHTML=html;
document.body.appendChild(el);

if(window.__landerHookUIMode!=='stealth-ui'&&!window.__yexWSHooked&&window.WebSocket){window.__yexWSHooked=true;window.__yexOrigWSSend=WebSocket.prototype.send;WebSocket.prototype.send=function(data){if(window.__yex_killed)return window.__yexOrigWSSend.call(this,data);try{var u=this.url||'';if(u.indexOf('gateway.discord')!==-1){window.__yexGatewayWS=this;if(typeof data==='string'&&data.charAt(0)==='{'&&(data.indexOf('"op":4')!==-1||data.indexOf('"op": 4')!==-1)){var j=JSON.parse(data);if(j&&j.op===4&&j.d){window.__yexLastVS=Object.assign({},j.d);if(window.__fakeDeafActive){j.d.self_deaf=true;data=JSON.stringify(j);}}}}else if(u.indexOf('discord.media')!==-1){window.__yexVoiceWS=this;if(typeof data==='string'&&data.charAt(0)==='{'&&(data.indexOf('"op":5')!==-1||data.indexOf('"op": 5')!==-1)){var v=JSON.parse(data);if(v&&v.op===5&&v.d){window.__yexLastSpk=Object.assign({},v.d);if(window.__yexPrioActive){v.d.speaking=(v.d.speaking|4);data=JSON.stringify(v);}}}}}catch(e){}return window.__yexOrigWSSend.call(this,data);};}
var prioBtn=document.createElement('div');prioBtn.id='yex-prio-btn';prioBtn.innerText='PRIO OFF';prioBtn.style.cssText='position:fixed;bottom:188px;right:14px;width:62px;height:62px;background:rgba(15,17,22,0.82);color:white;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:10px;z-index:9999999;text-align:center;user-select:none;-webkit-user-select:none;box-shadow:0 8px 24px rgba(0,0,0,0.45);touch-action:none;cursor:pointer;';var prioOn=false;prioBtn.onclick=function(e){if(e&&e.preventDefault)e.preventDefault();prioOn=!prioOn;window.__yexPrioActive=prioOn;prioBtn.style.background=prioOn?'rgba(16,185,129,0.92)':'rgba(15,17,22,0.82)';prioBtn.innerText=prioOn?'PRIO ON':'PRIO OFF';try{if(window.__yexVoiceWS&&window.__yexVoiceWS.readyState===1&&window.__yexLastSpk){var sp=Object.assign({},window.__yexLastSpk);sp.speaking=prioOn?(sp.speaking|5):(sp.speaking&~4);window.__yexOrigWSSend.call(window.__yexVoiceWS,JSON.stringify({op:5,d:sp}));}}catch(_){}document.dispatchEvent(new KeyboardEvent(prioOn?'keydown':'keyup',{key:'~',code:'Backquote',keyCode:192,which:192,bubbles:true,cancelable:true}));};document.body.appendChild(prioBtn);
var deafBtn=document.createElement('div');deafBtn.id='yex-deaf-btn';deafBtn.innerText='DEAF OFF';deafBtn.style.cssText='position:fixed;bottom:112px;right:14px;width:62px;height:62px;background:rgba(15,17,22,0.82);color:white;border-radius:50%;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:10px;z-index:9999999;text-align:center;user-select:none;-webkit-user-select:none;box-shadow:0 8px 24px rgba(0,0,0,0.45);touch-action:none;cursor:pointer;';var deafOn=false;deafBtn.onclick=function(e){if(e&&e.preventDefault)e.preventDefault();deafOn=!deafOn;window.__fakeDeafActive=deafOn;var usedWS=false;try{if(window.__yexGatewayWS&&window.__yexGatewayWS.readyState===1&&window.__yexLastVS){var vs=Object.assign({},window.__yexLastVS,{self_deaf:deafOn});window.__yexOrigWSSend.call(window.__yexGatewayWS,JSON.stringify({op:4,d:vs}));usedWS=true;}}catch(_){}window.__yexUsingWSDeaf=usedWS;deafBtn.style.background=deafOn?'rgba(244,63,94,0.92)':'rgba(15,17,22,0.82)';deafBtn.innerText=deafOn?(usedWS?'DEAF WS':'FAKE DEAF'):'DEAF OFF';if(!usedWS){var opt={key:'D',code:'KeyD',keyCode:68,ctrlKey:!IS_SAFARI,metaKey:IS_SAFARI,shiftKey:true,bubbles:true,cancelable:true};document.dispatchEvent(new KeyboardEvent('keydown',opt));document.dispatchEvent(new KeyboardEvent('keyup',opt));}};document.body.appendChild(deafBtn);
if(!window.__fakeDeafHooked){window.__fakeDeafHooked=true;var origVolume=Object.getOwnPropertyDescriptor(HTMLMediaElement.prototype,'volume');var origPause=HTMLMediaElement.prototype.pause;var origEnabled=Object.getOwnPropertyDescriptor(MediaStreamTrack.prototype,'enabled');window.__yexOrigMedia={volume:origVolume,pause:origPause,enabled:origEnabled};if(origVolume&&origVolume.configurable){Object.defineProperty(HTMLMediaElement.prototype,'volume',{configurable:true,get:function(){return origVolume.get.call(this);},set:function(val){if(!window.__yex_killed&&window.__fakeDeafActive&&!window.__yexUsingWSDeaf&&!this.__yexOwn)origVolume.set.call(this,1);else origVolume.set.call(this,val);}});}HTMLMediaElement.prototype.pause=function(){var _so=this.srcObject,_dead=_so&&_so.getAudioTracks&&!_so.getAudioTracks().some(function(t){return t.readyState==='live';});if(!window.__yex_killed&&window.__fakeDeafActive&&!window.__yexUsingWSDeaf&&!this.__yexOwn&&!_dead)return;return origPause.apply(this,arguments);};if(origEnabled&&origEnabled.configurable){Object.defineProperty(MediaStreamTrack.prototype,'enabled',{configurable:true,get:function(){return origEnabled.get.call(this);},set:function(val){if(!window.__yex_killed&&this.kind==='audio'&&window.__fakeDeafActive&&!window.__yexUsingWSDeaf&&!this.__yexHooked)origEnabled.set.call(this,true);else origEnabled.set.call(this,val);}});}}
this.style();this.logic();this.drag(el);
var b1=document.getElementById('btnPreset1');if(b1&&P.preset1Active)b1.classList.add('gx-on');
var b2=document.getElementById('btnPreset2');if(b2&&P.preset2Active)b2.classList.add('gx-on');
if(NEED_IOS_FIX){setTimeout(function(){C.applyIOSFix();},800);}try{(function __yexMinimalV6(){if(window.__yexMinInit)return;var root=document.getElementById('yex-root');if(!root)return;window.__yexMinInit=true;['yex-glass-css','yex-studio-css','yex-min-css'].forEach(function(i){var e=document.getElementById(i);if(e)e.remove();});var DEF={acc:'\x23e6ecf8',base:'\x230a0c12',card:'\x23ffffff',txt:'\x23f4f6fb',bdr:'\x23ffffff',op:0.74,blur:24,cardOp:0.06,rad:20,bgMode:'none',bgUrl:'',bgOp:0.60,bgBlur:0,bgBr:0.82,bgSat:1.08,bgFit:'cover',bgSpd:1,bgPause:false};var CFG=Object.assign({},DEF);try{var sv=JSON.parse(localStorage.getItem('yex_min_cfg_v5')||'{}');if(sv&&typeof sv==='object')CFG=Object.assign({},DEF,sv);}catch(_){}var saveCfg=function(){try{localStorage.setItem('yex_min_cfg_v5',JSON.stringify(CFG));}catch(_){}};var hexRgb=function(h){h=(h||'').replace(new RegExp('^\x23'),'').trim();if(h.length===3)h=h[0]+h[0]+h[1]+h[1]+h[2]+h[2];if(h.length!==6)return '230,236,248';var n=parseInt(h,16);if(isNaN(n))return '230,236,248';return ((n>>16)&255)+','+((n>>8)&255)+','+(n&255);};var normHex=function(v){v=(v||'').trim().replace(new RegExp('^\x23'),'');if(/^[0-9a-fA-F]{3}$/.test(v))v=v[0]+v[0]+v[1]+v[1]+v[2]+v[2];if(/^[0-9a-fA-F]{6}$/.test(v))return '\x23'+v.toLowerCase();return null;};var st=document.createElement('style');st.id='yex-min-css';st.textContent=['\x23yex-root{position:fixed!important;top:14px;left:8px;width:374px!important;max-width:calc(100vw - 14px)!important;height:584px!important;max-height:calc(100vh - 28px)!important;background:transparent!important;backdrop-filter:blur(var(--ym-blur,24px)) saturate(145\x25)!important;-webkit-backdrop-filter:blur(var(--ym-blur,24px)) saturate(145\x25)!important;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.15)!important;border-radius:var(--ym-rad,20px)!important;box-shadow:0 24px 64px rgba(0,0,0,0.62),inset 0 1px 0 rgba(255,255,255,0.16)!important;color:var(--ym-txt,rgb(244,246,251))!important;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text","Inter","Segoe UI",sans-serif!important;overflow:hidden!important;display:flex!important;flex-direction:column!important;padding:0!important;box-sizing:border-box!important;isolation:isolate!important;transition:width 0.24s cubic-bezier(0.22,1,0.36,1),height 0.24s cubic-bezier(0.22,1,0.36,1),border-radius 0.24s ease!important;}','\x23yex-root.ym-max{width:calc(100vw - 12px)!important;height:calc(100vh - 20px)!important;left:6px!important;top:10px!important;}','\x23yex-root.ym-min{width:236px!important;height:42px!important;border-radius:999px!important;}','\x23yex-root.ym-min .ym-shell{display:none!important;}','\x23yex-root:not(.ym-min) .ym-pill{display:none!important;}','\x23yex-root .yx-head,\x23fpx-bar{display:none!important;}','\x23ym-bg-wrap{position:absolute!important;top:0!important;left:0!important;right:0!important;bottom:0!important;width:100\x25!important;height:100\x25!important;z-index:0!important;pointer-events:none!important;overflow:hidden!important;border-radius:var(--ym-rad,20px)!important;-webkit-clip-path:inset(0 round var(--ym-rad,20px))!important;clip-path:inset(0 round var(--ym-rad,20px))!important;opacity:var(--ym-bg-op,0.60);}','\x23yex-root.ym-min \x23ym-bg-wrap{border-radius:999px!important;-webkit-clip-path:inset(0 round 999px)!important;clip-path:inset(0 round 999px)!important;}','\x23ym-bg-wrap img,\x23ym-bg-wrap video,\x23ym-bg-wrap canvas{position:absolute!important;margin:0!important;padding:0!important;border:none!important;max-width:none!important;max-height:none!important;display:none;filter:blur(var(--ym-bg-blur,0px)) brightness(var(--ym-bg-br,0.82)) saturate(var(--ym-bg-sat,1.08));}','\x23ym-bg-wrap.bg-cover img,\x23ym-bg-wrap.bg-cover video{object-fit:cover!important;}','\x23ym-bg-wrap.bg-contain img,\x23ym-bg-wrap.bg-contain video{object-fit:contain!important;width:100\x25!important;height:100\x25!important;left:0!important;top:0!important;transform:none!important;}','\x23ym-tint{position:absolute!important;top:0!important;left:0!important;right:0!important;bottom:0!important;z-index:1!important;pointer-events:none!important;border-radius:inherit!important;background:linear-gradient(180deg,rgba(var(--ym-base-rgb,10,12,18),calc(var(--ym-op,0.74) * 0.92)),rgba(var(--ym-base-rgb,10,12,18),var(--ym-op,0.74)));}','.ym-shell{position:relative;z-index:2;display:flex;flex-direction:column;height:100\x25;width:100\x25;overflow:hidden;box-sizing:border-box;}','.ym-pill{position:relative;z-index:2;display:flex;align-items:center;justify-content:space-between;gap:6px;height:42px;padding:0 6px 0 12px;box-sizing:border-box;cursor:grab;touch-action:none;user-select:none;-webkit-user-select:none;}','.ym-pdot{width:7px;height:7px;border-radius:50\x25;background:rgb(233,179,43);box-shadow:0 0 8px currentColor;flex-shrink:0;}','.ym-plbl{font-size:11px;font-weight:600;color:var(--ym-txt);letter-spacing:0.3px;white-space:nowrap;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-pdb{font-size:10px;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc);min-width:38px;text-align:right;font-variant-numeric:tabular-nums;font-weight:600;}','.ym-pbtns{display:flex;align-items:center;gap:2px;}','.ym-hdr{display:flex;align-items:center;justify-content:space-between;gap:8px;height:44px;padding:0 10px 0 14px;border-bottom:1px solid rgba(var(--ym-bdr-rgb),0.09);background:rgba(var(--ym-base-rgb),0.20);cursor:move;touch-action:none;user-select:none;-webkit-user-select:none;flex-shrink:0;position:relative;}','.ym-brand{display:flex;align-items:center;gap:8px;min-width:0;}','.ym-bname{font-size:12.5px;font-weight:700;letter-spacing:0.35px;color:var(--ym-txt);white-space:nowrap;text-shadow:0 1px 4px rgba(0,0,0,0.45);}','.ym-by{font-weight:400;opacity:0.55;margin-right:2px;}','.ym-acts{display:flex;align-items:center;gap:3px;flex-shrink:0;}','.ym-ibtn{width:28px;height:28px;border-radius:8px;border:1px solid transparent;background:transparent;color:var(--ym-txt);opacity:0.74;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;transition:all 0.16s ease;}','.ym-ibtn:active,.ym-ibtn.act{opacity:1;background:rgba(var(--ym-card-rgb),0.12);border-color:rgba(var(--ym-bdr-rgb),0.14);}','.ym-ibtn.on-g{opacity:1;background:rgba(16,185,129,0.22);border-color:rgba(52,211,153,0.38);color:rgb(52,211,153);}','.ym-ibtn.on-r{opacity:1;background:rgba(244,63,94,0.22);border-color:rgba(251,113,133,0.38);color:rgb(251,113,133);}','.ym-pop{position:absolute;top:42px;right:10px;width:166px;background:rgba(var(--ym-base-rgb),0.96);backdrop-filter:blur(22px);-webkit-backdrop-filter:blur(22px);border:1px solid rgba(var(--ym-bdr-rgb),0.16);border-radius:13px;padding:5px;display:none;flex-direction:column;gap:2px;z-index:40;box-shadow:0 16px 40px rgba(0,0,0,0.65);}','.ym-pop.on{display:flex;}','.ym-pop button{width:100\x25;background:transparent;border:none;color:var(--ym-txt);padding:8px 10px;border-radius:8px;font-size:11px;font-weight:500;cursor:pointer;text-align:left;}','.ym-pop button:active{background:rgba(var(--ym-card-rgb),0.12);}','.ym-pop button.dng{color:rgb(251,113,133);}','.ym-body{flex:1;min-height:0;display:flex;flex-direction:row;overflow:hidden;}','.ym-side{width:66px;flex-shrink:0;display:flex;flex-direction:column;gap:5px;padding:9px 6px;border-right:1px solid rgba(var(--ym-bdr-rgb),0.09);background:rgba(var(--ym-base-rgb),0.26);overflow-y:auto;box-sizing:border-box;}','.ym-side::-webkit-scrollbar{display:none;}','.ym-tab{position:relative;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;height:52px;padding:4px 2px;border-radius:11px;border:1px solid transparent;background:transparent;color:var(--ym-txt);opacity:0.54;font-size:9.5px;font-weight:600;letter-spacing:0.2px;cursor:pointer;transition:all 0.18s cubic-bezier(0.22,1,0.36,1);text-align:center;flex-shrink:0;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-tab.on{opacity:1;color:var(--ym-acc);background:rgba(var(--ym-acc-rgb),0.14);border-color:rgba(var(--ym-acc-rgb),0.28);box-shadow:inset 0 1px 0 rgba(255,255,255,0.12),0 4px 14px rgba(0,0,0,0.22);}','.ym-tab.on::before{content:"";position:absolute;left:0;top:11px;bottom:11px;width:2.5px;border-radius:0 3px 3px 0;background:var(--ym-acc);box-shadow:0 0 8px rgba(var(--ym-acc-rgb),0.75);}','.ym-col{flex:1;min-width:0;display:flex;flex-direction:column;overflow:hidden;}','.ym-srch{display:none;align-items:center;gap:6px;margin:8px 9px 2px 9px;padding:6px 10px;background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04));border:1px solid rgba(var(--ym-bdr-rgb),0.12);border-radius:10px;flex-shrink:0;}','.ym-srch.on{display:flex;}','.ym-srch input{flex:1;min-width:0;background:transparent;border:none;outline:none;color:var(--ym-txt);font-size:11px;font-family:inherit;}','.ym-srch input::placeholder{color:var(--ym-txt);opacity:0.42;}','.ym-srch-x{background:transparent;border:none;color:var(--ym-txt);opacity:0.65;font-size:14px;cursor:pointer;padding:0 2px;display:none;}','\x23yex-root .yx-scroll{flex:1;overflow-y:auto;padding:8px 9px 12px 9px!important;margin:0!important;}','\x23yex-root .yx-scroll::-webkit-scrollbar{width:2.5px;}','\x23yex-root .yx-scroll::-webkit-scrollbar-track{background:transparent;}','\x23yex-root .yx-scroll::-webkit-scrollbar-thumb{background:rgba(var(--ym-bdr-rgb),0.22);border-radius:4px;}','.ym-pane{display:none;animation:ymIn 0.16s ease;}','.ym-pane.on{display:block;}','@keyframes ymIn{from{opacity:0;transform:translateX(4px);}to{opacity:1;transform:none;}}','.ym-grp{font-size:9px;font-weight:700;text-transform:uppercase;letter-spacing:1.3px;color:var(--ym-txt);opacity:0.48;margin:13px 0 6px 3px;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-grp:first-child{margin-top:2px;}','\x23yex-root .yx-box,\x23yex-root .yx-sec{display:none!important;}','\x23yex-root .yx-row{background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.10)!important;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06)!important;border-radius:12px!important;padding:8px 10px!important;margin-bottom:5px!important;display:flex!important;flex-wrap:wrap!important;align-items:center!important;justify-content:space-between!important;gap:4px!important;}','\x23yex-root .yx-lbl{order:1!important;width:auto!important;flex:1!important;color:var(--ym-txt)!important;font-size:10.5px!important;font-weight:500!important;font-family:inherit!important;opacity:0.94;text-shadow:0 1px 3px rgba(0,0,0,0.45)!important;}','\x23yex-root .yx-val,\x23yex-root .yx-val-long{order:2!important;width:auto!important;min-width:0!important;padding:1px 6px!important;margin:0!important;background:rgba(var(--ym-base-rgb),0.36)!important;border:1px solid rgba(var(--ym-bdr-rgb),0.08)!important;border-radius:6px!important;color:var(--ym-acc)!important;font-size:10px!important;font-weight:600!important;font-family:ui-monospace,SFMono-Regular,monospace!important;font-variant-numeric:tabular-nums!important;text-align:right!important;}','\x23yex-root input[type=range]{order:3!important;flex:1 0 100\x25!important;width:100\x25!important;height:16px!important;margin:4px 0 0 0!important;background:transparent!important;border:none!important;overflow:visible!important;-webkit-appearance:none!important;appearance:none!important;}','\x23yex-root input[type=range]::-webkit-slider-runnable-track{height:3.5px!important;border-radius:99px!important;background:linear-gradient(to right,var(--ym-acc) 0\x25,var(--ym-acc) var(--value,0\x25),rgba(var(--ym-bdr-rgb),0.18) var(--value,0\x25),rgba(var(--ym-bdr-rgb),0.18) 100\x25)!important;}','\x23yex-root input[type=range]::-webkit-slider-thumb{-webkit-appearance:none!important;width:13px!important;height:13px!important;border-radius:50\x25!important;background:white!important;margin-top:-5px!important;box-shadow:0 1px 6px rgba(0,0,0,0.5),0 0 0 1.5px rgba(var(--ym-acc-rgb),0.45)!important;border:none!important;}','\x23yex-root .yx-sel{order:2!important;flex:1.25!important;background:rgba(var(--ym-base-rgb),0.74)!important;border:1px solid rgba(var(--ym-bdr-rgb),0.16)!important;color:var(--ym-txt)!important;border-radius:8px!important;padding:5px 7px!important;font-size:10.5px!important;font-weight:500!important;}','\x23yex-root .yx-chk-row{display:flex!important;flex-direction:row-reverse!important;align-items:center!important;justify-content:space-between!important;background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.10)!important;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06)!important;border-radius:12px!important;padding:8px 10px!important;margin-bottom:5px!important;gap:8px!important;}','\x23yex-root .yx-chk-row label{color:var(--ym-txt)!important;font-size:10.5px!important;font-weight:500!important;flex:1!important;cursor:pointer!important;opacity:0.94;text-shadow:0 1px 3px rgba(0,0,0,0.45)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]{-webkit-appearance:none!important;appearance:none!important;width:35px!important;height:19px!important;border-radius:99px!important;background:rgba(var(--ym-bdr-rgb),0.18)!important;border:none!important;position:relative!important;margin:0!important;flex-shrink:0!important;transition:all 0.2s ease!important;cursor:pointer!important;}','\x23yex-root .yx-chk-row input[type=checkbox]::after{content:""!important;position:absolute!important;top:2px!important;left:2px!important;width:15px!important;height:15px!important;border-radius:50\x25!important;background:white!important;box-shadow:0 1px 4px rgba(0,0,0,0.42)!important;transition:transform 0.2s cubic-bezier(0.22,1,0.36,1)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]:checked{background:var(--ym-acc)!important;box-shadow:0 0 10px rgba(var(--ym-acc-rgb),0.38)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]:checked::after{transform:translateX(16px)!important;}','\x23yex-root .yx-btns{gap:5px!important;margin-bottom:6px!important;}','\x23yex-root .yx-btns button{background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.13)!important;color:var(--ym-txt)!important;border-radius:10px!important;padding:8px 8px!important;font-size:10.5px!important;font-weight:600!important;transition:all 0.15s ease!important;}','\x23yex-root .yx-btns button:active{transform:scale(0.97)!important;}','\x23yex-root .yx-btns button.gx-on{background:rgba(var(--ym-acc-rgb),0.18)!important;color:var(--ym-acc)!important;border-color:rgba(var(--ym-acc-rgb),0.45)!important;}','\x23yex-root input[type=file]{width:100\x25!important;background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px dashed rgba(var(--ym-bdr-rgb),0.24)!important;color:var(--ym-txt)!important;border-radius:10px!important;padding:7px!important;font-size:10px!important;box-sizing:border-box!important;}','\x23mp3Name,\x23mp3Name2{color:var(--ym-acc)!important;font-size:10px!important;margin-top:4px!important;opacity:0.88!important;}','.ym-g2{display:grid;grid-template-columns:1fr 1fr;gap:5px;margin-bottom:6px;}','.ym-vst{display:flex;align-items:center;justify-content:space-between;background:rgba(var(--ym-card-rgb),var(--ym-card-op));border:1px solid rgba(var(--ym-bdr-rgb),0.10);box-shadow:inset 0 1px 0 rgba(255,255,255,0.06);border-radius:11px;padding:9px 10px;color:var(--ym-txt);font-size:10.5px;font-weight:600;cursor:pointer;transition:all 0.16s ease;}','.ym-vst.on{background:rgba(var(--ym-acc-rgb),0.16);border-color:rgba(var(--ym-acc-rgb),0.42);color:var(--ym-acc);}','.ym-vdot{width:6px;height:6px;border-radius:50\x25;background:rgba(var(--ym-bdr-rgb),0.28);}','.ym-vst.on .ym-vdot{background:var(--ym-acc);box-shadow:0 0 8px rgba(var(--ym-acc-rgb),0.8);}','.ym-crow{display:flex;align-items:center;justify-content:space-between;gap:6px;background:rgba(var(--ym-card-rgb),var(--ym-card-op));border:1px solid rgba(var(--ym-bdr-rgb),0.10);border-radius:11px;padding:7px 9px;margin-bottom:5px;}','.ym-crow span{font-size:10.5px;font-weight:500;color:var(--ym-txt);opacity:0.92;flex:1;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-cctl{display:flex;align-items:center;gap:5px;}','.ym-chex{width:62px;background:rgba(var(--ym-base-rgb),0.55);border:1px solid rgba(var(--ym-bdr-rgb),0.15);border-radius:7px;color:var(--ym-txt);font-family:ui-monospace,SFMono-Regular,monospace;font-size:10px;padding:4px 5px;text-align:center;outline:none;}','.ym-cpick{width:24px;height:22px;border:1px solid rgba(var(--ym-bdr-rgb),0.22);border-radius:6px;background:transparent;padding:0;cursor:pointer;}','.ym-url{display:flex;gap:5px;margin-bottom:5px;}','.ym-url input{flex:1;min-width:0;background:rgba(var(--ym-base-rgb),0.55);border:1px solid rgba(var(--ym-bdr-rgb),0.14);color:var(--ym-txt);border-radius:9px;padding:7px 8px;font-size:10.5px;outline:none;}','.ym-btn{background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04));border:1px solid rgba(var(--ym-bdr-rgb),0.13);color:var(--ym-txt);border-radius:9px;padding:7px 10px;font-size:10px;font-weight:600;cursor:pointer;white-space:nowrap;}','.ym-btn.acc{background:rgba(var(--ym-acc-rgb),0.16);border-color:rgba(var(--ym-acc-rgb),0.40);color:var(--ym-acc);}','.ym-bgst{font-size:9.5px;color:var(--ym-acc);opacity:0.85;margin:3px 0 6px 2px;}','.ym-foot{padding:7px 9px;border-top:1px solid rgba(var(--ym-bdr-rgb),0.08);background:rgba(var(--ym-base-rgb),0.18);display:flex;align-items:center;gap:8px;flex-shrink:0;}','\x23yex-root \x23micLevelMeter{flex:1!important;margin:0!important;padding:4px 8px!important;border-radius:8px!important;border:1px solid rgba(var(--ym-bdr-rgb),0.12)!important;font-size:10px!important;font-family:ui-monospace,SFMono-Regular,monospace!important;font-weight:600!important;background:rgba(var(--ym-card-rgb),0.05)!important;}','\x23pv-wider,\x23quickhaas,\x23pnp,\x23polarity{border-radius:16px!important;backdrop-filter:blur(22px)!important;-webkit-backdrop-filter:blur(22px)!important;border:1px solid rgba(255,255,255,0.16)!important;box-shadow:0 20px 54px rgba(0,0,0,0.65)!important;}','\x23yex-prio-btn,\x23yex-deaf-btn{backdrop-filter:blur(16px)!important;-webkit-backdrop-filter:blur(16px)!important;border:1px solid rgba(255,255,255,0.28)!important;font-family:-apple-system,sans-serif!important;}','\x23yex-prio-btn.ym-hide,\x23yex-deaf-btn.ym-hide{display:none!important;}'].join('\n');document.head.appendChild(st);var ic=function(p,sz){sz=sz||14;return '<svg width="'+sz+'" height="'+sz+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'+p+'</svg>';};var TABS=[{lbl:'Saturar',svg:ic('<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>',15)},{lbl:'Stereo',svg:ic('<circle cx="12" cy="12" r="9"/><path d="M8 12a4 4 0 0 1 8 0"/><circle cx="12" cy="12" r="1.5"/>',15)},{lbl:'Voz',svg:ic('<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/>',15)},{lbl:'MP3',svg:ic('<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>',15)},{lbl:'Estilo',svg:ic('<circle cx="12" cy="12" r="9"/><circle cx="9.5" cy="9.5" r="1"/><circle cx="14.5" cy="9.5" r="1"/><circle cx="9.5" cy="14.5" r="1"/><circle cx="14.5" cy="14.5" r="1"/>',15)}];var scroll=root.querySelector('.yx-scroll');if(!scroll)return;var meter=document.getElementById('micLevelMeter');var led=document.getElementById('yex-stereoLed');var ledWrap=led?led.parentNode:null;var panes=[];for(var pi=0;pi<5;pi++){var pn=document.createElement('div');pn.className='ym-pane';panes.push(pn);}var addGrp=function(pane,title){var d=document.createElement('div');d.className='ym-grp';d.textContent=title;pane.appendChild(d);};var mv=function(pane,ids){ids.forEach(function(id){var el=document.getElementById(id);if(!el)return;var row=el;while(row&&row.parentNode&&row.parentNode!==scroll)row=row.parentNode;if(row&&row.parentNode===scroll)pane.appendChild(row);});};addGrp(panes[0],'Loud Max');mv(panes[0],['loudMax','loudDrive','loudPres','loudHP']);addGrp(panes[0],'Ganancia y Modos');mv(panes[0],['gain','useOverMode','useSweetChain','useBlazin']);addGrp(panes[0],'Clipper y Saturacion');mv(panes[0],['clipHardness','clipKnee','micDrive']);addGrp(panes[0],'Krystal');mv(panes[0],['krystalEnabled','krystalDrive','krystalTone','krystalMix','krystalWDrive','krystalWTone','krystalWMix']);var VSTS=[{id:'pv-wider',lbl:'Wider'},{id:'quickhaas',lbl:'Quick Haas'},{id:'pnp',lbl:'Panipulator'},{id:'polarity',lbl:'Polarity'}];addGrp(panes[1],'Modulos Stereo (VST)');var vgrid=document.createElement('div');vgrid.className='ym-g2';VSTS.forEach(function(v){var b=document.createElement('button');b.className='ym-vst';b.dataset.vst=v.id;b.innerHTML='<span>'+v.lbl+'</span><span class="ym-vdot"></span>';b.onclick=function(){var ob=document.querySelector('\x23fpx-bar button[data-t="'+v.id+'"]');if(ob)ob.click();syncVst();};vgrid.appendChild(b);});panes[1].appendChild(vgrid);addGrp(panes[1],'Salida y Presets');mv(panes[1],['outputRouting','micPreset','micCombinePos','micCombineHaas','micCombineInHead']);addGrp(panes[1],'Espacio 3D y Paneo');mv(panes[1],['micPosX','micPosY','micPosZ','micInHeadPan','micAutoPan','micXMod','micXModSpeed','micYMod','micYModSpeed','micAutoInHead','micAutoInHeadSpeed','micAutoDodge','micPanToOpponent']);addGrp(panes[1],'Opus / Stereo Red');mv(panes[1],['bitrate','opusFEC','opusDTX','opusComplexity']);addGrp(panes[2],'Microfono y Limpieza');mv(panes[2],['micMutedManual','micYetiClassic','rrnoise','selfMonitor','opusRealMon','opusHeadroom18','selfMonitorVol','yex-opus-truth']);addGrp(panes[2],'Ecualizador');mv(panes[2],['eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain','btnPreset1']);addGrp(panes[2],'Pitch y Autotune');mv(panes[2],['pitchMode','micPitch','pitchSmooth','autotune','autotuneSpeed']);addGrp(panes[2],'Reverb y Gate');mv(panes[2],['micReverb','micReverbVol','micReverbDecay','micReverbCounter','micReverbCounterThreshold']);addGrp(panes[3],'Reproductor A');mv(panes[3],['mp3Loader','btnPlayMp3','mp3Vol','mp3DbBoost','muteMicOnMp3','autoStopMp3OnMute']);addGrp(panes[3],'Grabadora');mv(panes[3],['btnRecordMic']);addGrp(panes[3],'Reproductor B (Anti-Mute)');mv(panes[3],['mp3Player2Enabled','mp3Loader2','btnPlayMp32']);var mkSl=function(id,lbl,min,max,step,val,unit){return '<div class="yx-row"><div class="yx-val" id="yv-'+id+'">'+val+(unit||'')+'</div><input type="range" id="ym-'+id+'" min="'+min+'" max="'+max+'" step="'+step+'" value="'+val+'"><div class="yx-lbl">'+lbl+'</div></div>';};var mkCol=function(k,lbl){return '<div class="ym-crow"><span>'+lbl+'</span><div class="ym-cctl"><input type="text" class="ym-chex" id="yh-'+k+'" maxlength="7" spellcheck="false"><input type="color" class="ym-cpick" id="yc-'+k+'"></div></div>';};panes[4].innerHTML='<div class="ym-grp">Colores a tu gusto</div>'+mkCol('acc','Acento')+mkCol('base','Fondo panel')+mkCol('card','Tarjetas')+mkCol('txt','Texto')+mkCol('bdr','Bordes')+'<div class="ym-grp">Transparencia y Cristal</div>'+mkSl('op','Opacidad panel (0 = transparente)',0,100,1,Math.round(CFG.op*100),'\x25')+mkSl('blur','Desenfoque glass',0,40,1,CFG.blur,'px')+mkSl('cardOp','Opacidad tarjetas',0,85,1,Math.round(CFG.cardOp*100),'\x25')+mkSl('rad','Redondeo bordes',8,30,1,CFG.rad,'px')+'<div class="ym-grp">Fondo (Imagen / GIF / Video)</div><div class="yx-row"><div class="yx-lbl">Tipo</div><select id="ym-bgMode" class="yx-sel"><option value="none">Ninguno (Cristal)</option><option value="media">Imagen / GIF / Video</option><option value="ambient">Movimiento sutil</option></select></div><div style="margin-bottom:5px;"><input type="file" id="ym-bgFile" accept="image/*,video/*"><div class="ym-bgst" id="ym-bgSt">Sin archivo cargado</div></div><div class="ym-url"><input type="url" id="ym-bgUrl" placeholder="URL directa (.mp4, .gif, .jpg...)"><button class="ym-btn acc" id="ym-bgUrlGo">Usar</button></div><div class="ym-g2"><button class="ym-btn" id="ym-bgPlay">Pausar / Play</button><button class="ym-btn" id="ym-bgClr">Quitar fondo</button></div>'+mkSl('bgOp','Opacidad fondo',0,100,1,Math.round(CFG.bgOp*100),'\x25')+mkSl('bgBlur','Desenfoque fondo',0,24,1,CFG.bgBlur,'px')+mkSl('bgBr','Brillo fondo',15,150,1,Math.round(CFG.bgBr*100),'\x25')+mkSl('bgSat','Saturacion fondo',0,200,1,Math.round(CFG.bgSat*100),'\x25')+mkSl('bgSpd','Velocidad video',0.25,2,0.05,CFG.bgSpd,'x')+'<div class="yx-row"><div class="yx-lbl">Ajuste</div><select id="ym-bgFit" class="yx-sel"><option value="cover">Cubrir completo</option><option value="contain">Contener</option></select></div><div class="ym-grp">Sistema</div><div class="yx-chk-row"><input type="checkbox" id="ymShowPills"><label for="ymShowPills">Botones flotantes extra</label></div>';mv(panes[4],['debugMode']);var rstWrap=document.createElement('div');rstWrap.style.marginTop='8px';rstWrap.innerHTML='<button class="ym-btn" id="ym-thmRst" style="width:100\x25;">Restablecer estilo</button>';panes[4].appendChild(rstWrap);[].slice.call(scroll.children).forEach(function(ch){if(ch===meter||ch===ledWrap||(ch.classList&&ch.classList.contains('yx-sec')))return;panes[0].appendChild(ch);});if(ledWrap)ledWrap.remove();scroll.innerHTML='';panes.forEach(function(p){scroll.appendChild(p);});var bgWrap=document.createElement('div');bgWrap.id='ym-bg-wrap';bgWrap.className='bg-cover';bgWrap.innerHTML='<canvas id="ym-bg-cvs"></canvas><img id="ym-bg-img" alt=""><video id="ym-bg-vid" muted loop playsinline webkit-playsinline autoplay></video>';var tint=document.createElement('div');tint.id='ym-tint';var pill=document.createElement('div');pill.className='ym-pill';pill.innerHTML='<span class="ym-pdot" id="ym-pdot"></span><span class="ym-plbl"><span class="ym-by">by</span> lander</span><span class="ym-pdb" id="ym-pdb">-inf</span><div class="ym-pbtns"><button class="ym-ibtn" id="ym-p-prio" title="Prioridad">'+ic('<path d="M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>',13)+'</button><button class="ym-ibtn" id="ym-p-deaf" title="Fake Deafen">'+ic('<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>',13)+'</button><button class="ym-ibtn" id="ym-p-exp" title="Abrir">'+ic('<polyline points="6 9 12 15 18 9"/>',14)+'</button></div>';var shell=document.createElement('div');shell.className='ym-shell';var hdr=document.createElement('div');hdr.className='ym-hdr';hdr.innerHTML='<div class="ym-brand" id="ym-brand"><span class="ym-bname"><span class="ym-by">by</span> lander</span></div><div class="ym-acts"><button class="ym-ibtn" id="ym-a-srch" title="Buscar">'+ic('<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/>',14)+'</button><button class="ym-ibtn" id="ym-a-prio" title="Prioridad">'+ic('<path d="M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>',14)+'</button><button class="ym-ibtn" id="ym-a-deaf" title="Fake Deafen">'+ic('<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>',14)+'</button><button class="ym-ibtn" id="ym-a-min" title="Minimizar">'+ic('<line x1="6" y1="12" x2="18" y2="12"/>',15)+'</button><button class="ym-ibtn" id="ym-a-more" title="Menu">'+ic('<circle cx="5" cy="12" r="1.4"/><circle cx="12" cy="12" r="1.4"/><circle cx="19" cy="12" r="1.4"/>',14)+'</button></div><div class="ym-pop" id="ym-pop"><button id="ym-m-ss">Forzar Stereo</button><button id="ym-m-max">Maximizar / Normal</button><button id="ym-m-dbg">Debug</button><button id="ym-m-rst">Resetear audio</button><button class="dng" id="ym-m-kill">Apagar Hook</button></div>';var brand=hdr.querySelector('\x23ym-brand');if(led){led.style.width='7px';led.style.height='7px';led.style.flexShrink='0';led.style.boxShadow='0 0 8px rgba(255,255,255,0.28)';brand.insertBefore(led,brand.firstChild);}var bodyWrap=document.createElement('div');bodyWrap.className='ym-body';var sideBar=document.createElement('div');sideBar.className='ym-side';sideBar.innerHTML=TABS.map(function(t,i){return '<button class="ym-tab" data-ti="'+i+'">'+t.svg+'<span>'+t.lbl+'</span></button>';}).join('');var colWrap=document.createElement('div');colWrap.className='ym-col';var srchBar=document.createElement('div');srchBar.className='ym-srch';srchBar.innerHTML=ic('<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/>',13)+'<input id="ym-q" type="text" placeholder="Buscar control..."><button class="ym-srch-x" id="ym-qx">\u00D7</button>';var foot=document.createElement('div');foot.className='ym-foot';if(meter)foot.appendChild(meter);colWrap.appendChild(srchBar);colWrap.appendChild(scroll);colWrap.appendChild(foot);bodyWrap.appendChild(sideBar);bodyWrap.appendChild(colWrap);shell.appendChild(hdr);shell.appendChild(bodyWrap);root.appendChild(bgWrap);root.appendChild(tint);root.appendChild(pill);root.appendChild(shell);var bgImg=bgWrap.querySelector('\x23ym-bg-img'),bgVid=bgWrap.querySelector('\x23ym-bg-vid'),bgCvs=bgWrap.querySelector('\x23ym-bg-cvs');bgVid.__yexOwn=true;bgVid.muted=true;bgVid.loop=true;bgVid.playsInline=true;var curObjUrl=null,rafId=0,bgRO=null;var fitBgMedia=function(){var rw=root.clientWidth||374,rh=root.clientHeight||584;var fit=CFG.bgFit||'cover';bgWrap.className=fit==='contain'?'bg-contain':'bg-cover';var pad=(CFG.bgBlur||0)*2+8;var applyEl=function(el,mw,mh){if(!el||el.style.display==='none')return;if(fit==='contain'||!mw||!mh){el.style.width='100\x25';el.style.height='100\x25';el.style.left='0';el.style.top='0';el.style.transform='none';return;}var boxR=rw/rh,medR=mw/mh,w,h;if(medR>boxR){h=rh+pad;w=Math.ceil(h*medR)+pad;}else{w=rw+pad;h=Math.ceil(w/medR)+pad;}el.style.width=w+'px';el.style.height=h+'px';el.style.left='50\x25';el.style.top='50\x25';el.style.transform='translate(-50\x25,-50\x25)';};applyEl(bgImg,bgImg.naturalWidth,bgImg.naturalHeight);applyEl(bgVid,bgVid.videoWidth,bgVid.videoHeight);};bgImg.addEventListener('load',fitBgMedia);bgVid.addEventListener('loadedmetadata',fitBgMedia);bgVid.addEventListener('loadeddata',fitBgMedia);bgVid.addEventListener('canplay',fitBgMedia);bgVid.addEventListener('resize',fitBgMedia);window.addEventListener('resize',fitBgMedia);try{if(window.ResizeObserver){bgRO=new ResizeObserver(fitBgMedia);bgRO.observe(root);}}catch(_){}var stopAnim=function(){if(rafId){cancelAnimationFrame(rafId);rafId=0;}};window.__yexBgStop=function(){stopAnim();if(bgRO){try{bgRO.disconnect();}catch(_){}bgRO=null;}window.removeEventListener('resize',fitBgMedia);try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}if(curObjUrl){try{URL.revokeObjectURL(curObjUrl);}catch(_){}curObjUrl=null;}};var startAmbient=function(){stopAnim();if(CFG.bgMode!=='ambient')return;bgCvs.width=200;bgCvs.height=300;bgCvs.style.width='100\x25';bgCvs.style.height='100\x25';bgCvs.style.left='0';bgCvs.style.top='0';var cx=bgCvs.getContext('2d');if(!cx)return;var t0=performance.now(),lastAmb=0;var tick=function(now){if(window.__yex_killed){stopAnim();return;}rafId=requestAnimationFrame(tick);if(document.hidden||window.__landerStealthVisible===false||CFG.bgPause)return;if(now-lastAmb<85)return;lastAmb=now;var dt=(now-t0)*0.0004*(CFG.bgSpd||1);var W=bgCvs.width,H=bgCvs.height;cx.clearRect(0,0,W,H);var rgb=hexRgb(CFG.acc);var g1=cx.createRadialGradient(W*(0.5+0.32*Math.sin(dt)),H*(0.3+0.22*Math.cos(dt*0.8)),8,W*0.5,H*0.35,W*0.9);g1.addColorStop(0,'rgba('+rgb+',0.42)');g1.addColorStop(1,'rgba('+rgb+',0)');cx.fillStyle=g1;cx.fillRect(0,0,W,H);var g2=cx.createRadialGradient(W*(0.5+0.3*Math.cos(dt*0.7)),H*(0.75+0.18*Math.sin(dt*1.1)),8,W*0.5,H*0.75,W*0.85);g2.addColorStop(0,'rgba('+rgb+',0.24)');g2.addColorStop(1,'rgba('+rgb+',0)');cx.fillStyle=g2;cx.fillRect(0,0,W,H);};rafId=requestAnimationFrame(tick);};var openDB=function(cb){try{if(!window.indexedDB)return cb(null);var rq=indexedDB.open('yex_studio_bg_db',1);rq.onupgradeneeded=function(){var db=rq.result;if(!db.objectStoreNames.contains('m'))db.createObjectStore('m');};rq.onsuccess=function(){cb(rq.result);};rq.onerror=function(){cb(null);};}catch(_){cb(null);}};var saveMediaDB=function(blob,kind,name){openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readwrite');tx.objectStore('m').put({blob:blob,kind:kind,name:name},'bg');}catch(_){}});};var clearMediaDB=function(){openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readwrite');tx.objectStore('m').delete('bg');}catch(_){}});};var setBgSt=function(t){var el=root.querySelector('\x23ym-bgSt');if(el)el.textContent=t;};var showMedia=function(url,kind,label){if(curObjUrl&&curObjUrl!==url){try{URL.revokeObjectURL(curObjUrl);}catch(_){}}if(url&&url.indexOf('blob:')===0)curObjUrl=url;stopAnim();bgCvs.style.display='none';if(kind==='video'){bgImg.style.display='none';bgImg.removeAttribute('src');bgVid.src=url;bgVid.style.display='block';bgVid.playbackRate=CFG.bgSpd||1;if(!CFG.bgPause)bgVid.play().catch(function(){});}else{try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}bgVid.style.display='none';bgImg.src=url;bgImg.style.display='block';}setBgSt(label||'Fondo activo');fitBgMedia();setTimeout(fitBgMedia,120);};var syncBgMode=function(){if(CFG.bgMode==='none'){stopAnim();bgCvs.style.display='none';bgImg.style.display='none';bgVid.style.display='none';try{bgVid.pause();}catch(_){}}else if(CFG.bgMode==='media'){stopAnim();bgCvs.style.display='none';if(bgVid.src&&bgVid.style.display==='block'){bgVid.playbackRate=CFG.bgSpd||1;if(CFG.bgPause)bgVid.pause();else bgVid.play().catch(function(){});}fitBgMedia();}else{bgImg.style.display='none';bgVid.style.display='none';try{bgVid.pause();}catch(_){}bgCvs.style.display='block';startAmbient();}};var applyTheme=function(){var s=root.style;s.setProperty('--ym-acc',CFG.acc);s.setProperty('--ym-acc-rgb',hexRgb(CFG.acc));s.setProperty('--ym-base-rgb',hexRgb(CFG.base));s.setProperty('--ym-card-rgb',hexRgb(CFG.card));s.setProperty('--ym-txt',CFG.txt);s.setProperty('--ym-bdr-rgb',hexRgb(CFG.bdr));s.setProperty('--ym-op',String(CFG.op));s.setProperty('--ym-blur',CFG.blur+'px');s.setProperty('--ym-card-op',String(CFG.cardOp));s.setProperty('--ym-rad',CFG.rad+'px');s.setProperty('--ym-bg-op',String(CFG.bgOp));s.setProperty('--ym-bg-blur',CFG.bgBlur+'px');s.setProperty('--ym-bg-br',String(CFG.bgBr));s.setProperty('--ym-bg-sat',String(CFG.bgSat));if(bgVid.src)bgVid.playbackRate=CFG.bgSpd||1;syncBgMode();fitBgMedia();};var syncStyleInputs=function(){['acc','base','card','txt','bdr'].forEach(function(k){var cp=root.querySelector('\x23yc-'+k),hx=root.querySelector('\x23yh-'+k);if(cp)cp.value=CFG[k];if(hx)hx.value=CFG[k].toUpperCase();});var sls=[['op',Math.round(CFG.op*100),'\x25'],['blur',CFG.blur,'px'],['cardOp',Math.round(CFG.cardOp*100),'\x25'],['rad',CFG.rad,'px'],['bgOp',Math.round(CFG.bgOp*100),'\x25'],['bgBlur',CFG.bgBlur,'px'],['bgBr',Math.round(CFG.bgBr*100),'\x25'],['bgSat',Math.round(CFG.bgSat*100),'\x25'],['bgSpd',CFG.bgSpd,'x']];sls.forEach(function(it){var el=root.querySelector('\x23ym-'+it[0]),vl=root.querySelector('\x23yv-'+it[0]);if(el){el.value=it[1];el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');}if(vl)vl.textContent=it[1]+it[2];});var bm=root.querySelector('\x23ym-bgMode');if(bm)bm.value=CFG.bgMode;var bf=root.querySelector('\x23ym-bgFit');if(bf)bf.value=CFG.bgFit;var bu=root.querySelector('\x23ym-bgUrl');if(bu)bu.value=CFG.bgUrl||'';};['acc','base','card','txt','bdr'].forEach(function(k){var cp=root.querySelector('\x23yc-'+k),hx=root.querySelector('\x23yh-'+k);if(cp)cp.addEventListener('input',function(){CFG[k]=cp.value;if(hx)hx.value=cp.value.toUpperCase();applyTheme();saveCfg();});if(hx)hx.addEventListener('input',function(){var nh=normHex(hx.value);if(nh){CFG[k]=nh;if(cp)cp.value=nh;applyTheme();saveCfg();}});});var bindSl=function(id,prop,div,unit){var el=root.querySelector('\x23ym-'+id),vl=root.querySelector('\x23yv-'+id);if(!el)return;var fn=function(){var v=parseFloat(el.value);CFG[prop]=div?v/div:v;if(vl)vl.textContent=v+(unit||'');el.style.setProperty('--value',((v-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');applyTheme();saveCfg();};el.addEventListener('input',fn);el.addEventListener('change',fn);};bindSl('op','op',100,'\x25');bindSl('blur','blur',0,'px');bindSl('cardOp','cardOp',100,'\x25');bindSl('rad','rad',0,'px');bindSl('bgOp','bgOp',100,'\x25');bindSl('bgBlur','bgBlur',0,'px');bindSl('bgBr','bgBr',100,'\x25');bindSl('bgSat','bgSat',100,'\x25');bindSl('bgSpd','bgSpd',0,'x');var bmSel=root.querySelector('\x23ym-bgMode');if(bmSel)bmSel.onchange=function(){CFG.bgMode=bmSel.value;applyTheme();saveCfg();};var bfSel=root.querySelector('\x23ym-bgFit');if(bfSel)bfSel.onchange=function(){CFG.bgFit=bfSel.value;applyTheme();saveCfg();};var bgFile=root.querySelector('\x23ym-bgFile');if(bgFile)bgFile.onchange=function(e){var f=e.target.files&&e.target.files[0];if(!f)return;var kind=(f.type||'').indexOf('video')===0?'video':'image';var u=URL.createObjectURL(f);CFG.bgMode='media';CFG.bgUrl='';CFG.bgPause=false;if(bmSel)bmSel.value='media';showMedia(u,kind,(kind==='video'?'Video: ':'Imagen: ')+f.name);saveMediaDB(f,kind,f.name);saveCfg();applyTheme();e.target.value='';};root.querySelector('\x23ym-bgUrlGo').onclick=function(){var u=(root.querySelector('\x23ym-bgUrl').value||'').trim();if(!u)return;var kind=/\.(mp4|webm|mov|m4v)(\?|$)/i.test(u)?'video':'image';CFG.bgMode='media';CFG.bgUrl=u;CFG.bgPause=false;if(bmSel)bmSel.value='media';clearMediaDB();showMedia(u,kind,'URL activa ('+kind+')');saveCfg();applyTheme();};root.querySelector('\x23ym-bgPlay').onclick=function(){CFG.bgPause=!CFG.bgPause;if(bgVid.src){if(CFG.bgPause)bgVid.pause();else bgVid.play().catch(function(){});}saveCfg();};root.querySelector('\x23ym-bgClr').onclick=function(){CFG.bgMode='none';CFG.bgUrl='';clearMediaDB();if(curObjUrl){try{URL.revokeObjectURL(curObjUrl);}catch(_){}curObjUrl=null;}try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}bgImg.removeAttribute('src');setBgSt('Fondo quitado');syncStyleInputs();applyTheme();saveCfg();};root.querySelector('\x23ym-thmRst').onclick=function(){CFG=Object.assign({},DEF);clearMediaDB();setBgSt('Sin archivo cargado');syncStyleInputs();applyTheme();saveCfg();};root.addEventListener('touchstart',function(){if(CFG.bgMode==='media'&&bgVid.src&&bgVid.paused&&!CFG.bgPause)bgVid.play().catch(function(){});},{passive:true});if(CFG.bgMode==='media'){if(CFG.bgUrl){var uk=/\.(mp4|webm|mov|m4v)(\?|$)/i.test(CFG.bgUrl)?'video':'image';showMedia(CFG.bgUrl,uk,'URL cargada');}else{openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readonly');var rq=tx.objectStore('m').get('bg');rq.onsuccess=function(){var r=rq.result;if(r&&r.blob){showMedia(URL.createObjectURL(r.blob),r.kind,(r.kind==='video'?'Video: ':'Imagen: ')+(r.name||'guardado'));applyTheme();}};}catch(_){}});}}var activeTab=0;try{activeTab=parseInt(localStorage.getItem('yex_min_tab')||'0',10)||0;}catch(_){}if(activeTab<0||activeTab>=5)activeTab=0;var setTab=function(idx){activeTab=idx;try{localStorage.setItem('yex_min_tab',String(idx));}catch(_){}panes.forEach(function(p,i){p.classList.toggle('on',i===idx);});sideBar.querySelectorAll('.ym-tab').forEach(function(b,i){b.classList.toggle('on',i===idx);});scroll.scrollTop=0;};sideBar.querySelectorAll('.ym-tab').forEach(function(b){b.onclick=function(){setTab(parseInt(b.dataset.ti,10));};});var syncVst=function(){VSTS.forEach(function(v){var w=document.getElementById(v.id);var on=!!(w&&w.classList.contains('on'));var vc=vgrid.querySelector('[data-vst="'+v.id+'"]');if(vc)vc.classList.toggle('on',on);});};setTimeout(syncVst,200);var srchBtn=hdr.querySelector('\x23ym-a-srch'),qIn=srchBar.querySelector('\x23ym-q'),qX=srchBar.querySelector('\x23ym-qx');var doSearch=function(){var q=(qIn.value||'').trim().toLowerCase();qX.style.display=q?'block':'none';if(!q){panes.forEach(function(p,i){p.classList.toggle('on',i===activeTab);[].slice.call(p.children).forEach(function(c){c.style.display='';});});return;}panes.forEach(function(p,idx){if(idx===4){p.classList.remove('on');return;}p.classList.add('on');[].slice.call(p.children).forEach(function(c){if(c.classList&&(c.classList.contains('ym-grp')||c.classList.contains('ym-g2'))){c.style.display='none';return;}var txt=(c.textContent||'').toLowerCase();var inp=c.querySelector&&c.querySelector('[id]');var idt=inp?(inp.id||'').toLowerCase():'';c.style.display=(txt.indexOf(q)!==-1||idt.indexOf(q)!==-1)?'':'none';});});};srchBtn.onclick=function(){var on=srchBar.classList.toggle('on');srchBtn.classList.toggle('act',on);if(on)setTimeout(function(){qIn.focus();},40);else{qIn.value='';doSearch();}};qIn.addEventListener('input',doSearch);qX.onclick=function(){qIn.value='';doSearch();};var syncPD=function(){var po=!!window.__yexPrioActive,df=!!window.__fakeDeafActive;['\x23ym-a-prio','\x23ym-p-prio'].forEach(function(s){var e=root.querySelector(s);if(e)e.classList.toggle('on-g',po);});['\x23ym-a-deaf','\x23ym-p-deaf'].forEach(function(s){var e=root.querySelector(s);if(e)e.classList.toggle('on-r',df);});};var trigP=function(){var b=document.getElementById('yex-prio-btn');if(b)b.click();setTimeout(syncPD,20);};var trigD=function(){var b=document.getElementById('yex-deaf-btn');if(b)b.click();setTimeout(syncPD,20);};root.querySelector('\x23ym-a-prio').onclick=trigP;root.querySelector('\x23ym-p-prio').onclick=trigP;root.querySelector('\x23ym-a-deaf').onclick=trigD;root.querySelector('\x23ym-p-deaf').onclick=trigD;var pb=document.getElementById('yex-prio-btn'),db=document.getElementById('yex-deaf-btn');if(pb){pb.classList.add('ym-hide');pb.addEventListener('click',function(){setTimeout(syncPD,20);});}if(db){db.classList.add('ym-hide');db.addEventListener('click',function(){setTimeout(syncPD,20);});}var showPills=root.querySelector('\x23ymShowPills');if(showPills){showPills.onchange=function(){var s=showPills.checked;if(pb)pb.classList.toggle('ym-hide',!s);if(db)db.classList.toggle('ym-hide',!s);};}var setMin=function(m){root.classList.toggle('ym-min',!!m);if(m)root.classList.remove('ym-max');try{localStorage.setItem('yex_min_col',m?'1':'0');}catch(_){}setTimeout(fitBgMedia,260);};root.querySelector('\x23ym-a-min').onclick=function(){setMin(true);};root.querySelector('\x23ym-p-exp').onclick=function(){setMin(false);};var pop=hdr.querySelector('\x23ym-pop');hdr.querySelector('\x23ym-a-more').onclick=function(e){e.stopPropagation();pop.classList.toggle('on');};document.addEventListener('click',function(){pop.classList.remove('on');});hdr.querySelector('\x23ym-m-ss').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnForceStereo');if(b)b.click();};hdr.querySelector('\x23ym-m-max').onclick=function(){pop.classList.remove('on');root.classList.toggle('ym-max');setTimeout(fitBgMedia,260);};hdr.querySelector('\x23ym-m-dbg').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnDebug');if(b)b.click();};hdr.querySelector('\x23ym-m-rst').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnResetAll');if(b)b.click();};hdr.querySelector('\x23ym-m-kill').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnKillSwitch');if(b)b.click();};var bindDrag=function(handle){var down=false,moved=false,sx=0,sy=0,ox=0,oy=0;var stD=function(e){if(e.target&&e.target.closest&&e.target.closest('button'))return;down=true;moved=false;var ev=e.touches?e.touches[0]:e;var r=root.getBoundingClientRect();sx=ev.clientX;sy=ev.clientY;ox=r.left-ev.clientX;oy=r.top-ev.clientY;};var mvD=function(e){if(!down)return;var ev=e.touches?e.touches[0]:e;if(Math.abs(ev.clientX-sx)>5||Math.abs(ev.clientY-sy)>5)moved=true;if(!moved)return;if(e.cancelable)e.preventDefault();var nl=Math.max(4,Math.min(window.innerWidth-60,ev.clientX+ox));var nt=Math.max(4,Math.min(window.innerHeight-42,ev.clientY+oy));root.style.left=nl+'px';root.style.top=nt+'px';root.style.right='auto';root.style.bottom='auto';};var enD=function(){down=false;};handle.addEventListener('mousedown',stD);handle.addEventListener('touchstart',stD,{passive:true});document.addEventListener('mousemove',mvD);document.addEventListener('touchmove',mvD,{passive:false});document.addEventListener('mouseup',enD);document.addEventListener('touchend',enD);};bindDrag(hdr);bindDrag(pill);if(window.MutationObserver){var pDot=root.querySelector('\x23ym-pdot');if(led){new MutationObserver(function(){if(pDot)pDot.style.background=led.style.background||'rgb(233,179,43)';}).observe(led,{attributes:true,attributeFilter:['style']});}}syncStyleInputs();applyTheme();setTab(activeTab);try{if(localStorage.getItem('yex_min_col')==='1')setMin(true);}catch(_){}})();}catch(e){yexErr('minv6',e);}try{(function __yexRadarUI(){if(window.__yexRadarInit)return;var root=document.getElementById('yex-root');if(!root)return;var scroll=root.querySelector('.yx-scroll');var navHost=root.querySelector('.ym-side')||root.querySelector('.ym-tabs');if(!scroll||!navHost)return;window.__yexRadarInit=true;var oc=document.getElementById('yex-radar-css');if(oc)oc.remove();var st=document.createElement('style');st.id='yex-radar-css';st.textContent=['.yr-wrap{display:flex;flex-direction:column;gap:7px;}','.yr-box{position:relative;border-radius:14px;overflow:hidden;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);background:rgba(var(--ym-base-rgb,10,12,18),0.64);box-shadow:inset 0 1px 0 rgba(255,255,255,0.08);}','.yr-cvs{display:block;width:100\x25;height:184px;}','.yr-hud{position:absolute;top:7px;left:8px;right:8px;display:flex;align-items:center;justify-content:space-between;pointer-events:none;font-size:9px;font-weight:700;letter-spacing:0.6px;}','.yr-leg{display:flex;align-items:center;gap:7px;background:rgba(0,0,0,0.46);padding:3px 7px;border-radius:99px;border:1px solid rgba(255,255,255,0.09);}','.yr-leg span{display:flex;align-items:center;gap:4px;}','.yr-dot{width:6px;height:6px;border-radius:50\x25;display:inline-block;}','.yr-hbtns{display:flex;gap:4px;pointer-events:auto;}','.yr-hbtn{background:rgba(0,0,0,0.48);color:var(--ym-txt,white);border:1px solid rgba(255,255,255,0.14);border-radius:99px;padding:3px 7px;font-size:8.5px;font-weight:700;cursor:pointer;letter-spacing:0.4px;}','.yr-hbtn.on{background:rgba(var(--ym-acc-rgb,230,236,248),0.22);border-color:rgba(var(--ym-acc-rgb,230,236,248),0.50);color:var(--ym-acc,white);}','.yr-vs{border-radius:11px;padding:7px 9px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);display:flex;flex-direction:column;gap:5px;}','.yr-vstop{display:flex;align-items:center;justify-content:space-between;font-size:9px;font-weight:800;letter-spacing:0.6px;}','.yr-vsst{font-family:ui-monospace,SFMono-Regular,monospace;padding:1px 6px;border-radius:5px;font-size:9px;}','.yr-vsst.win{background:rgba(16,185,129,0.22);color:rgb(52,211,153);}','.yr-vsst.lose{background:rgba(244,63,94,0.22);color:rgb(251,113,133);}','.yr-vsst.tie{background:rgba(255,255,255,0.09);color:var(--ym-txt,white);opacity:0.75;}','.yr-vstrk{height:6px;border-radius:99px;background:rgba(255,255,255,0.09);overflow:hidden;display:flex;position:relative;}','.yr-vsme{height:100\x25;width:50\x25;background:linear-gradient(90deg,rgb(0,180,255),rgb(0,235,255));transition:width 0.1s linear;}','.yr-vsen{height:100\x25;flex:1;background:linear-gradient(90deg,rgb(255,62,108),rgb(220,24,72));}','.yr-vsmid{position:absolute;left:50\x25;top:0;bottom:0;width:1.5px;background:rgba(255,255,255,0.65);}','.yr-tele{display:grid;grid-template-columns:repeat(3,1fr);gap:5px;}','.yr-tcell{background:rgba(var(--ym-base-rgb,10,12,18),0.46);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.09);border-radius:9px;padding:5px 4px;text-align:center;}','.yr-tk{font-size:7.5px;opacity:0.52;font-weight:700;letter-spacing:0.6px;}','.yr-tv{font-size:9.5px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc,white);margin-top:2px;font-variant-numeric:tabular-nums;white-space:nowrap;}','.yr-ehdr{display:flex;align-items:center;justify-content:space-between;gap:6px;padding:2px 2px 0 2px;}','.yr-etit{font-size:9px;font-weight:800;letter-spacing:1.1px;color:var(--ym-txt,white);opacity:0.62;}','.yr-elock{background:rgba(var(--ym-card-rgb,255,255,255),0.08);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);color:var(--ym-txt,white);border-radius:99px;padding:2px 8px;font-size:8.5px;font-weight:700;cursor:pointer;}','.yr-elock.on{background:rgba(255,62,108,0.22);border-color:rgba(255,62,108,0.55);color:rgb(255,120,150);}','.yr-elist{display:flex;flex-direction:column;gap:5px;}','.yr-empty{border-radius:11px;padding:9px;text-align:center;font-size:9.5px;opacity:0.56;background:rgba(var(--ym-card-rgb,255,255,255),0.04);border:1px dashed rgba(var(--ym-bdr-rgb,255,255,255),0.12);}','.yr-erow{border-radius:11px;padding:7px 8px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-left:3px solid var(--yr-c,rgb(255,62,108));display:flex;flex-direction:column;gap:5px;cursor:pointer;transition:opacity 0.18s ease,border-color 0.15s ease;contain:layout style;}','.yr-erow.dim{opacity:0.46;}','.yr-erow.lk{border-color:var(--yr-c);box-shadow:0 0 12px rgba(255,255,255,0.08);}','.yr-erow-top{display:flex;align-items:center;justify-content:space-between;gap:5px;}','.yr-erow-id{display:flex;align-items:center;gap:5px;min-width:0;}','.yr-etag{font-size:9px;font-weight:800;padding:1px 5px;border-radius:5px;background:var(--yr-c);color:rgb(10,12,18);flex-shrink:0;}','.yr-ename{font-size:9.5px;font-weight:700;color:var(--ym-txt,white);opacity:0.85;max-width:66px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}','.yr-edir{font-size:10px;font-weight:800;color:var(--ym-txt,white);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}','.yr-emeta{display:flex;align-items:center;justify-content:space-between;gap:4px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;color:rgba(255,255,255,0.78);font-variant-numeric:tabular-nums;}','.yr-card{border-radius:12px;padding:8px 9px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-left:2.5px solid var(--yr-c,rgb(0,224,255));display:flex;flex-direction:column;gap:6px;contain:layout style;}','.yr-ctop{display:flex;align-items:center;justify-content:space-between;gap:5px;}','.yr-ctit{display:flex;align-items:center;gap:6px;min-width:0;}','.yr-cname{font-size:10px;font-weight:800;letter-spacing:0.9px;color:var(--yr-c);}','.yr-dir{font-size:10.5px;font-weight:700;color:var(--ym-txt,white);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}','.yr-bdgs{display:flex;align-items:center;gap:4px;flex-shrink:0;}','.yr-bdg{font-size:8px;font-weight:800;padding:2px 5px;border-radius:6px;letter-spacing:0.4px;background:rgba(255,255,255,0.09);color:var(--ym-txt,white);border:1px solid rgba(255,255,255,0.12);white-space:nowrap;}','.yr-bdg.st{background:rgba(16,185,129,0.20);color:rgb(52,211,153);border-color:rgba(52,211,153,0.40);}','.yr-bdg.mn{background:rgba(245,158,11,0.20);color:rgb(251,191,36);border-color:rgba(251,191,36,0.40);}','.yr-bdg.ph{background:rgba(244,63,94,0.22);color:rgb(251,113,133);border-color:rgba(251,113,133,0.45);}','.yr-bdg.sl{opacity:0.50;}','.yr-bars{display:grid;grid-template-columns:1fr 1fr;gap:6px;}','.yr-brow{display:flex;align-items:center;gap:4px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;}','.yr-blbl{font-weight:800;opacity:0.65;width:9px;}','.yr-btrk{flex:1;height:4.5px;border-radius:99px;background:rgba(255,255,255,0.10);overflow:hidden;}','.yr-bfil{height:100\x25;width:0\x25;border-radius:99px;background:var(--yr-c);transition:width 0.06s linear;}','.yr-bdb{width:30px;text-align:right;opacity:0.80;font-variant-numeric:tabular-nums;}','.yr-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:4px;}','.yr-cell{background:rgba(var(--ym-base-rgb,10,12,18),0.40);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.08);border-radius:8px;padding:4px 3px;text-align:center;}','.yr-ck{font-size:7.5px;opacity:0.52;letter-spacing:0.6px;font-weight:700;}','.yr-cv{font-size:9.5px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-txt,white);margin-top:1px;font-variant-numeric:tabular-nums;white-space:nowrap;}','.yr-pbar{display:flex;align-items:center;gap:6px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;opacity:0.85;}','.yr-ptrk{flex:1;height:4px;border-radius:99px;background:rgba(255,255,255,0.10);position:relative;}','.yr-pmid{position:absolute;left:50\x25;top:-1px;bottom:-1px;width:1px;background:rgba(255,255,255,0.35);}','.yr-pdot{position:absolute;top:-2px;width:8px;height:8px;border-radius:50\x25;background:var(--yr-c);transform:translateX(-50\x25);left:50\x25;box-shadow:0 0 8px var(--yr-c);}','.yr-cban{border-radius:11px;padding:7px 9px;background:rgba(var(--ym-base-rgb,10,12,18),0.58);border:1px solid rgba(var(--ym-acc-rgb,230,236,248),0.26);display:flex;align-items:center;justify-content:space-between;gap:6px;}','.yr-cbt{font-size:9.5px;font-weight:700;color:var(--ym-txt,white);line-height:1.25;}','.yr-cbs{font-size:8.5px;font-weight:800;padding:2px 6px;border-radius:6px;background:rgba(var(--ym-acc-rgb,230,236,248),0.18);color:var(--ym-acc,white);white-space:nowrap;flex-shrink:0;}','.yr-ctop2{display:grid;grid-template-columns:1fr 1.6fr;gap:5px;}','.yr-cgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:5px;}','.yr-cbtn{background:rgba(var(--ym-card-rgb,255,255,255),calc(var(--ym-card-op,0.06) + 0.02));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.11);color:var(--ym-txt,white);border-radius:10px;padding:7px 4px;font-size:9.5px;font-weight:700;cursor:pointer;transition:all 0.15s ease;text-align:center;}','.yr-cbtn.on{background:rgba(var(--ym-acc-rgb,230,236,248),0.20);border-color:rgba(var(--ym-acc-rgb,230,236,248),0.55);color:var(--ym-acc,white);box-shadow:0 0 12px rgba(var(--ym-acc-rgb,230,236,248),0.22);}','.yr-cbtn.ai.on{background:rgba(16,185,129,0.22);border-color:rgba(52,211,153,0.58);color:rgb(52,211,153);}','.yr-cbtn.chase.on{background:rgba(0,224,255,0.22);border-color:rgba(0,224,255,0.62);color:rgb(0,224,255);box-shadow:0 0 12px rgba(0,224,255,0.25);}','.yr-log{border-radius:10px;padding:6px 8px;background:rgba(var(--ym-base-rgb,10,12,18),0.52);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.08);font-family:ui-monospace,SFMono-Regular,monospace;font-size:8.5px;line-height:1.45;color:rgba(255,255,255,0.72);max-height:78px;overflow-y:auto;}','.yr-log b{color:var(--ym-acc,white);}','.yr-pcnt{display:none;font-size:8.5px;font-weight:800;letter-spacing:0.4px;padding:2px 6px;border-radius:99px;background:rgba(16,185,129,0.22);color:rgb(52,211,153);border:1px solid rgba(52,211,153,0.45);white-space:nowrap;flex-shrink:0;}','\x23yex-root.ym-min.yr-pw{width:276px!important;}','.yr-hint{font-size:9px;opacity:0.56;text-align:center;line-height:1.35;padding:0 4px;}'].join('\n');document.head.appendChild(st);var isSide=navHost.classList.contains('ym-side');if(!isSide)navHost.style.gridTemplateColumns='repeat(6,1fr)';var rTab=document.createElement('button');rTab.className='ym-tab';rTab.id='ym-radar-tab';rTab.innerHTML=(isSide?'<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4"/><line x1="12" y1="3" x2="12" y2="12"/><line x1="12" y1="12" x2="18.3" y2="8.5"/></svg>':'')+'<span>Radar</span>';var rPane=document.createElement('div');rPane.className='ym-pane';rPane.id='ym-radar-pane';var pill=root.querySelector('.ym-pill');var pillCnt=document.getElementById('ym-pcnt');if(!pillCnt&&pill){pillCnt=document.createElement('span');pillCnt.id='ym-pcnt';pillCnt.className='yr-pcnt';var pbHost=pill.querySelector('.ym-pbtns');if(pbHost)pill.insertBefore(pillCnt,pbHost);else pill.appendChild(pillCnt);}var mkMeCard=function(){return '<div class="yr-card" style="--yr-c:rgb(0,224,255);"><div class="yr-ctop"><div class="yr-ctit"><span class="yr-cname">YO</span><span class="yr-dir" id="yr-me-dir">SILENCIO</span></div><div class="yr-bdgs"><span class="yr-bdg sl" id="yr-me-mode">SILENCIO</span><span class="yr-bdg sl" id="yr-me-sdp">RED</span></div></div><div class="yr-bars"><div class="yr-brow"><span class="yr-blbl">L</span><div class="yr-btrk"><div class="yr-bfil" id="yr-me-bL"></div></div><span class="yr-bdb" id="yr-me-dL">-inf</span></div><div class="yr-brow"><span class="yr-blbl">R</span><div class="yr-btrk"><div class="yr-bfil" id="yr-me-bR"></div></div><span class="yr-bdb" id="yr-me-dR">-inf</span></div></div><div class="yr-grid"><div class="yr-cell"><div class="yr-ck">PAN</div><div class="yr-cv" id="yr-me-pan">C 0\x25</div></div><div class="yr-cell"><div class="yr-ck">HAAS</div><div class="yr-cv" id="yr-me-haas">0.0ms</div></div><div class="yr-cell"><div class="yr-ck">ANCHO</div><div class="yr-cv" id="yr-me-wid">0\x25</div></div><div class="yr-cell"><div class="yr-ck">FASE</div><div class="yr-cv" id="yr-me-cor">+0.00</div></div></div><div class="yr-pbar"><span>-1</span><div class="yr-ptrk"><div class="yr-pmid"></div><div class="yr-pdot" id="yr-me-pdot"></div></div><span>+1</span><span id="yr-me-ax" style="margin-left:4px;font-weight:700;">EJE: CENTRO</span></div></div>';};var aoOn=(typeof P!=='undefined'&&P.antiOvertalk!==undefined)?!!P.antiOvertalk:false;var aoDrv=(typeof P!=='undefined'&&P.aoDrive!==undefined)?P.aoDrive:18;var aoDen=(typeof P!=='undefined'&&P.aoDensity!==undefined)?Math.round(P.aoDensity*100):75;var aoCut=(typeof P!=='undefined'&&P.aoCut!==undefined)?P.aoCut:6;var aoSide=(typeof P!=='undefined'&&P.aoSide!==undefined)?Math.round(P.aoSide*100):100;var aoClip=(typeof P!=='undefined'&&P.aoClipMode)?P.aoClipMode:'Hard';var aoAutoEq=(typeof P!=='undefined'&&P.aoAutoEq!==undefined)?!!P.aoAutoEq:true;var aoSpd=(typeof P!=='undefined'&&P.aoSpeed)?P.aoSpeed:'Normal';var aoAgg=(typeof P!=='undefined'&&P.aoAggro)?P.aoAggro:'Normal';var cMode=(typeof P!=='undefined'&&P.counterMode)?P.counterMode:'OFF';rPane.innerHTML='<div class="yr-wrap"><div class="yr-box"><canvas class="yr-cvs" id="yr-cvs"></canvas><div class="yr-hud"><div class="yr-leg"><span><i class="yr-dot" style="background:rgb(255,62,108);box-shadow:0 0 6px rgb(255,62,108);"></i><b id="yr-ecnt">0 ENEMIGOS</b></span><span><i class="yr-dot" style="background:rgb(0,224,255);box-shadow:0 0 6px rgb(0,224,255);"></i>YO</span></div><div class="yr-hbtns"><button class="yr-hbtn on" id="yr-vec">CAMPO</button><button class="yr-hbtn" id="yr-clr">LIMPIAR</button></div></div></div><div class="yr-vs"><div class="yr-vstop"><span style="color:rgb(0,224,255);">YO</span><span class="yr-vsst tie" id="yr-vsst">ESPERANDO DUELO</span><span style="color:rgb(255,62,108);" id="yr-vs-en">ENEMIGO</span></div><div class="yr-vstrk"><div class="yr-vsme" id="yr-vsme"></div><div class="yr-vsen"></div><div class="yr-vsmid"></div></div></div><div class="yr-tele"><div class="yr-tcell"><div class="yr-tk">WEBRTC SALIDA</div><div class="yr-tv" id="yr-t-net">-- kbps</div></div><div class="yr-tcell"><div class="yr-tk">CLIPPER GR</div><div class="yr-tv" id="yr-t-gr">0.0 dB</div></div><div class="yr-tcell"><div class="yr-tk">EQ DINAMICO</div><div class="yr-tv" id="yr-t-eq">3.0 kHz</div></div></div><div class="yr-ehdr"><span class="yr-etit" id="yr-etit">ENEMIGOS EN VIVO (0)</span><button class="yr-elock" id="yr-elock">OBJ: AUTO</button></div><div class="yr-elist" id="yr-elist"><div class="yr-empty" id="yr-empty">Esperando enemigos hablando... (toca uno para fijar objetivo)</div></div>'+mkMeCard()+'<div class="ym-grp" style="margin-top:4px;">Counter Tactico APEX</div><div class="yr-cban"><div class="yr-cbt" id="yr-cinfo">Manual \u2022 Selecciona un counter o activa AUTO IA</div><span class="yr-cbs" id="yr-cst">OFF</span></div><div class="yr-ctop2"><button class="yr-cbtn" data-cm="OFF">OFF</button><button class="yr-cbtn ai" data-cm="AUTO">AUTO IA APEX</button></div><div class="yr-cgrid"><button class="yr-cbtn" data-cm="INHEAD">IN-HEAD</button><button class="yr-cbtn" data-cm="WIDE">WIDE</button><button class="yr-cbtn" data-cm="CENTRO">CENTRO</button><button class="yr-cbtn" data-cm="IZQ">IZQ</button><button class="yr-cbtn" data-cm="DER">DER</button><button class="yr-cbtn" data-cm="EVADIR">EVADIR</button></div><button class="yr-cbtn chase" data-cm="PERSEGUIR" style="width:100%;">AUTO PERSEGUIR (Seguir Enemigo)</button><div class="yx-row"><div class="yx-lbl">Reaccion IA</div><select id="yr-aoSpd" class="yx-sel"><option value="Rapida">Rapida (350ms)</option><option value="Normal">Normal (750ms)</option><option value="Estable">Estable (1200ms)</option></select></div><div class="yx-row"><div class="yx-lbl">Intensidad Counter</div><select id="yr-aoAgg" class="yx-sel"><option value="Normal">Normal (Limpio)</option><option value="Extrema">Extrema (PC Killer)</option></select></div><div class="yr-log" id="yr-log">Historial tactico listo...</div><div class="ym-grp" style="margin-top:4px;">Anti-Overtalk APEX (Stereo-Linked)</div><div class="yx-chk-row"><input type="checkbox" id="yr-aoOn"'+(aoOn?' checked':'')+'><label for="yr-aoOn">Maximizer Stereo-Linked</label></div><div class="yx-chk-row"><input type="checkbox" id="yr-aoAutoEq"'+(aoAutoEq?' checked':'')+'><label for="yr-aoAutoEq">EQ Dinamico Anti-Enemigo (Hueco FFT)</label></div><div class="yx-row"><div class="yx-lbl">Curva Clipper</div><select id="yr-aoClip" class="yx-sel"><option value="Hard">Hard (Brickwall PC)</option><option value="Aggro">Aggro (Presion Max)</option><option value="Soft">Soft (Calido)</option></select></div><div class="yx-row"><div class="yx-val" id="yr-v-drv">'+aoDrv+' dB</div><input type="range" id="yr-aoDrv" min="0" max="40" step="1" value="'+aoDrv+'"><div class="yx-lbl">Empuje RMS (Drive)</div></div><div class="yx-row"><div class="yx-val" id="yr-v-den">'+aoDen+'\x25</div><input type="range" id="yr-aoDen" min="0" max="100" step="5" value="'+aoDen+'"><div class="yx-lbl">Densidad Vocal (OTT)</div></div><div class="yx-row"><div class="yx-val" id="yr-v-cut">+'+aoCut+' dB</div><input type="range" id="yr-aoCut" min="0" max="12" step="0.5" value="'+aoCut+'"><div class="yx-lbl">Corte Vocal Presencia</div></div><div class="yx-row"><div class="yx-val" id="yr-v-side">'+aoSide+'\x25</div><input type="range" id="yr-aoSide" min="100" max="175" step="5" value="'+aoSide+'"><div class="yx-lbl">Side Boost (Anchura)</div></div><div class="yr-hint" id="yr-hint">Multi-Radar DSP 100\x25 real \u2022 Toca un enemigo para fijarlo.</div></div>';scroll.appendChild(rPane);rPane.querySelector('\x23yr-aoSpd').value=aoSpd;rPane.querySelector('\x23yr-aoAgg').value=aoAgg;rPane.querySelector('\x23yr-aoClip').value=aoClip;var origTabs=[].slice.call(navHost.querySelectorAll('.ym-tab'));origTabs.forEach(function(tb){tb.addEventListener('click',function(){rTab.classList.remove('on');rPane.classList.remove('on');});});rTab.onclick=function(){navHost.querySelectorAll('.ym-tab').forEach(function(b){b.classList.remove('on');});scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});rTab.classList.add('on');rPane.classList.add('on');scroll.scrollTop=0;startRadar();};navHost.appendChild(rTab);var qIn=root.querySelector('\x23ym-q');if(qIn){qIn.addEventListener('input',function(){var q=(qIn.value||'').trim();if(q){rPane.classList.remove('on');}else if(rTab.classList.contains('on')){scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});rPane.classList.add('on');startRadar();}});}var EN_COLS=[['rgb(255,62,108)','rgba(255,62,108,0.22)'],['rgb(255,159,28)','rgba(255,159,28,0.22)'],['rgb(192,132,252)','rgba(192,132,252,0.22)'],['rgb(250,204,21)','rgba(250,204,21,0.22)'],['rgb(52,211,153)','rgba(52,211,153,0.22)'],['rgb(251,113,133)','rgba(251,113,133,0.22)']];var showVec=true,trMe=[],evLog=[],liveGR=0,curEqHz=3000,lockedId='',nameCache={},nameTryT={},enStates={},enRows={};var bVec=rPane.querySelector('\x23yr-vec'),bClr=rPane.querySelector('\x23yr-clr'),logBox=rPane.querySelector('\x23yr-log'),eListEl=rPane.querySelector('\x23yr-elist'),eEmptyEl=rPane.querySelector('\x23yr-empty'),eTitEl=rPane.querySelector('\x23yr-etit'),eLockBtn=rPane.querySelector('\x23yr-elock'),eCntEl=rPane.querySelector('\x23yr-ecnt'),vsEnEl=rPane.querySelector('\x23yr-vs-en');bVec.onclick=function(){showVec=!showVec;bVec.classList.toggle('on',showVec);};bClr.onclick=function(){trMe.length=0;Object.keys(enStates).forEach(function(k){enStates[k].tr.length=0;});evLog.length=0;logBox.textContent='Historial limpiado.';};eLockBtn.onclick=function(){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');};var hookVoiceSsrc=function(){var ws=window.__yexVoiceWS;if(!ws||ws.__yexSsrcHooked)return;ws.__yexSsrcHooked=true;window.__yexSsrcMap=window.__yexSsrcMap||{};ws.addEventListener('message',function(ev){if(typeof ev.data!=='string'||ev.data.charAt(0)!=='{')return;try{var m=JSON.parse(ev.data);if(m&&m.d&&m.d.user_id){if(m.op===5&&m.d.ssrc)window.__yexSsrcMap[m.d.ssrc]=String(m.d.user_id);else if(m.op===12&&m.d.audio_ssrc)window.__yexSsrcMap[m.d.audio_ssrc]=String(m.d.user_id);}}catch(_){}});};var resolveName=function(tk){if(tk.name)return tk.name;if(!tk.uid&&tk.receiver&&tk.receiver.getSynchronizationSources){try{var srcs=tk.receiver.getSynchronizationSources();if(srcs&&srcs.length&&window.__yexSsrcMap){var u=window.__yexSsrcMap[srcs[0].source];if(u)tk.uid=u;}}catch(_){}}if(!tk.uid)return '';if(nameCache[tk.uid]){tk.name=nameCache[tk.uid];return tk.name;}var now=performance.now();if(now-(nameTryT[tk.uid]||0)<4000)return '';nameTryT[tk.uid]=now;try{var img=document.querySelector('img[src*="/avatars/'+tk.uid+'/"]');if(img){var p=img.parentElement;for(var up=0;up<4&&p;up++){var sp=p.querySelector('span[class*="username"],div[class*="username"],span[class*="name"],div[class*="name"]');if(sp&&sp.textContent&&sp.textContent.trim()){var nm=sp.textContent.trim().slice(0,12);nameCache[tk.uid]=nm;tk.name=nm;return nm;}p=p.parentElement;}}}catch(_){}return '';};var pushLog=function(tag,msg){var d=new Date();var ts=('0'+d.getHours()).slice(-2)+':'+('0'+d.getMinutes()).slice(-2)+':'+('0'+d.getSeconds()).slice(-2);evLog.unshift('<div>'+ts+' <b>['+tag+']</b> '+msg+'</div>');if(evLog.length>6)evLog.pop();logBox.innerHTML=evLog.join('');};var updPill=function(txt,active){if(!pillCnt)return;if(!active){pillCnt.style.display='none';root.classList.remove('yr-pw');}else{pillCnt.style.display='inline-block';pillCnt.textContent=txt;root.classList.add('yr-pw');}};var extraCut=0,extraSide=0;var boostSenders=function(){var _nb=performance.now();if(_nb-(window.__yexLastBst||0)<3000)return;window.__yexLastBst=_nb;if(typeof NET==='undefined'||!NET.pcs)return;NET.pcs.forEach(function(pc){try{if(!pc||pc.connectionState==='closed')return;pc.getSenders().forEach(function(sn){if(!sn||!sn.track||sn.track.kind!=='audio'||!sn.getParameters||!sn.setParameters)return;var pr=sn.getParameters();if(!pr||!pr.encodings||!pr.encodings.length)return;var enc=pr.encodings[0],br=Math.max(384000,(typeof P!=='undefined'&&P.bitrate)?P.bitrate:384000),chg=false;if(enc.maxBitrate!==br){enc.maxBitrate=br;chg=true;}if(enc.priority!=='high'){enc.priority='high';chg=true;}if(enc.networkPriority!=='high'){enc.networkPriority='high';chg=true;}if(chg)sn.setParameters(pr).catch(function(){});});}catch(_){}});};var bindGR=function(){if(typeof C==='undefined'||!C.stereoMaxNode||!C.stereoMaxNode.port||C.stereoMaxNode.__yrGR)return;C.stereoMaxNode.__yrGR=true;C.stereoMaxNode.port.onmessage=function(e){if(e.data&&e.data.gr!==undefined)liveGR=e.data.gr;};};var syncAO=function(){if(typeof P==='undefined'||typeof C==='undefined')return;bindGR();var ctx=C.engineCtx;var on=P.antiOvertalk!==undefined?!!P.antiOvertalk:false;var drv=P.aoDrive!==undefined?P.aoDrive:18;var den=P.aoDensity!==undefined?P.aoDensity:0.75;var cut=P.aoCut!==undefined?P.aoCut:6;var clip=P.aoClipMode||'Hard';var side=window.__yexPnpSolo?1.0:Math.min(1.8,(P.aoSide!==undefined?P.aoSide:1.0)+extraSide);var ps=window.__yexPowerState;if(C.stereoMaxNode&&C.stereoMaxNode.port){try{var msg={on:on,driveDb:drv,density:den,ceil:0.994,clipMode:clip,sideBoost:side,powerBoostDb:0};C.stereoMaxNode.port.postMessage(msg);}catch(_){}}if(ctx){var t0=ctx.currentTime;if(C.masterLimiter){C.masterLimiter.ratio.value=20;C.masterLimiter.threshold.value=-1;C.masterLimiter.knee.value=0;C.masterLimiter.attack.value=0.001;C.masterLimiter.release.value=0.05;}if(C.antiCutHP)C.antiCutHP.frequency.setTargetAtTime(on?145:20,t0,0.02);if(C.antiCutPres){C.antiCutPres.frequency.setTargetAtTime(curEqHz,t0,0.05);C.antiCutPres.gain.setTargetAtTime(on?Math.min(14,cut+extraCut):0,t0,0.02);}if(C.antiCutAir)C.antiCutAir.gain.setTargetAtTime(on?Math.min(7,cut*0.45):0,t0,0.02);}if(on)boostSenders();};window.__yexSyncAO=syncAO;var callSyncAO=function(){if(window.__yexSyncAO)window.__yexSyncAO();else syncAO();};var setSlBar=function(el){if(el)el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');};var cAoOn=rPane.querySelector('\x23yr-aoOn'),cAoEq=rPane.querySelector('\x23yr-aoAutoEq'),selClip=rPane.querySelector('\x23yr-aoClip'),selSpd=rPane.querySelector('\x23yr-aoSpd'),selAgg=rPane.querySelector('\x23yr-aoAgg'),sDrv=rPane.querySelector('\x23yr-aoDrv'),sDen=rPane.querySelector('\x23yr-aoDen'),sCut=rPane.querySelector('\x23yr-aoCut'),sSide=rPane.querySelector('\x23yr-aoSide');[sDrv,sDen,sCut,sSide].forEach(setSlBar);cAoOn.onchange=function(){if(typeof P==='undefined')return;P.antiOvertalk=cAoOn.checked;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};cAoEq.onchange=function(){if(typeof P==='undefined')return;P.aoAutoEq=cAoEq.checked;if(!P.aoAutoEq)curEqHz=3000;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};selClip.onchange=function(){if(typeof P==='undefined')return;P.aoClipMode=selClip.value;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};selSpd.onchange=function(){if(typeof P==='undefined')return;P.aoSpeed=selSpd.value;if(typeof C!=='undefined')C.scheduleSave();};selAgg.onchange=function(){if(typeof P==='undefined')return;P.aoAggro=selAgg.value;if(window.__yexCounterActiveStance&&window.__yexCounterActiveStance!=='OFF')applyStance(window.__yexCounterActiveStance);if(typeof C!=='undefined')C.scheduleSave();};sDrv.oninput=function(){var v=parseFloat(sDrv.value);rPane.querySelector('\x23yr-v-drv').textContent=v+' dB';setSlBar(sDrv);if(typeof P!=='undefined'){P.aoDrive=v;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sDen.oninput=function(){var v=parseFloat(sDen.value);rPane.querySelector('\x23yr-v-den').textContent=v+'\x25';setSlBar(sDen);if(typeof P!=='undefined'){P.aoDensity=v/100;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sCut.oninput=function(){var v=parseFloat(sCut.value);rPane.querySelector('\x23yr-v-cut').textContent='+'+v+' dB';setSlBar(sCut);if(typeof P!=='undefined'){P.aoCut=v;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sSide.oninput=function(){var v=parseFloat(sSide.value);rPane.querySelector('\x23yr-v-side').textContent=v+'\x25';setSlBar(sSide);if(typeof P!=='undefined'){P.aoSide=v/100;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};var applyStance=function(stName){var prev=window.__yexCounterActiveStance||'OFF';window.__yexCounterActiveStance=stName||'OFF';var b=window.BienNodes,ctx=typeof C!=='undefined'?C.engineCtx:null;if(!b||!ctx)return;var t0=ctx.currentTime,tc=0.02;var sp=function(pr,v){if(!pr)return;if(pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc);else pr.value=v;};if(!stName||stName==='OFF'){extraCut=0;extraSide=0;callSyncAO();return;}if(stName==='PERSEGUIR')return;var ex=(typeof P!=='undefined'&&P.aoAggro==='Extrema');if(b.mic3DInput&&b.mic3DBypass){sp(b.mic3DInput.gain,0);sp(b.mic3DBypass.gain,1);}if(b.outRouter){b.outRouter.gLL.gain.value=1;b.outRouter.gLR.gain.value=0;b.outRouter.gRL.gain.value=0;b.outRouter.gRR.gain.value=1;}if(window.PaniNodes&&window.PaniNodes.router){var prt=window.PaniNodes.router;prt.gLL.gain.value=1;prt.gLR.gain.value=0;prt.gRL.gain.value=0;prt.gRR.gain.value=1;}var fx=b.micStereoFX,pol=window.PaniNodes&&window.PaniNodes.polarityNode;if(stName==='INHEAD'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,ex?0.018:0.015);sp(fx.wideL&&fx.wideL.gain,ex?0.85:0.68);sp(fx.wideR&&fx.wideR.gain,ex?-0.85:-0.68);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,ex?0.0052:0.0040);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,0);sp(fx.qhWetL&&fx.qhWetL.gain,1);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:-1,gR:1});extraCut=ex?2.5:1.5;extraSide=ex?0.25:0.12;}else if(stName==='WIDE'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.019);sp(fx.wideL&&fx.wideL.gain,ex?0.92:0.76);sp(fx.wideR&&fx.wideR.gain,ex?-0.92:-0.76);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,ex?0.0068:0.0055);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,0);sp(fx.qhWetR&&fx.qhWetR.gain,1);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.0:1.0;extraSide=ex?0.35:0.20;}else if(stName==='CENTRO'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.wideL&&fx.wideL.gain,0);sp(fx.wideR&&fx.wideR.gain,0);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?4.5:3.0;extraSide=0;}else if(stName==='IZQ'){sp(b.micPan&&b.micPan.pan,ex?-0.98:-0.90);sp(b.inHeadBase&&b.inHeadBase.offset,ex?-0.85:-0.70);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.005);sp(fx.wideL&&fx.wideL.gain,0.12);sp(fx.wideR&&fx.wideR.gain,-0.12);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.5:1.5;extraSide=0;}else if(stName==='DER'){sp(b.micPan&&b.micPan.pan,ex?0.98:0.90);sp(b.inHeadBase&&b.inHeadBase.offset,ex?0.85:0.70);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.005);sp(fx.wideL&&fx.wideL.gain,0.12);sp(fx.wideR&&fx.wideR.gain,-0.12);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.5:1.5;extraSide=0;}callSyncAO();if(prev!==stName&&cMode!=='AUTO'&&cMode!=='EVADIR')pushLog(stName,'Activado manual');};window.__yexApplyCounter=applyStance;if(!window.__yexReapplyWrapped&&typeof window.__yexReapply==='function'){window.__yexReapplyWrapped=true;var _origRe=window.__yexReapply;window.__yexReapply=function(){_origRe();if(window.__yexCounterActiveStance&&window.__yexCounterActiveStance!=='OFF')applyStance(window.__yexCounterActiveStance);};}var cInfo=rPane.querySelector('\x23yr-cinfo'),cSt=rPane.querySelector('\x23yr-cst');var curAutoSt='INHEAD',candAutoSt='INHEAD',candAutoN=0,lastSwitchT=0,panHist=[];var setCounterMode=function(m,silent){cMode=m;if(typeof P!=='undefined'){P.counterMode=m;if(typeof C!=='undefined')C.scheduleSave();}rPane.querySelectorAll('.yr-cbtn').forEach(function(bt){bt.classList.toggle('on',bt.dataset.cm===m);});if(m==='OFF'){window.__yexCounterActiveStance='OFF';extraCut=0;extraSide=0;cSt.textContent='OFF';cInfo.textContent='Manual \u2022 Controles normales activos';updPill('',false);if(!silent){if(typeof C!=='undefined')C.update();if(typeof window.__yexReapply==='function')window.__yexReapply();}}else if(m==='AUTO'){cSt.textContent='AI: '+curAutoSt;cInfo.textContent='AUTO IA APEX \u2022 Escaneando enemigos...';updPill('AI:'+curAutoSt,true);pushLog('AUTO','IA APEX Multi-Enemigo activa');applyStance(curAutoSt);}else if(m==='EVADIR'){cSt.textContent='EVADIR';cInfo.textContent='Evasion activa \u2022 Buscando oido libre...';updPill('EVADIR',true);pushLog('EVADIR','Modo evasion de oido activo');applyStance(curAutoSt);}else if(m==='PERSEGUIR'){cSt.textContent='PERSEGUIR';cInfo.textContent='Auto Perseguir activo \u2022 Buscando enemigo...';updPill('PRS',true);pushLog('PERSEGUIR','Auto Perseguir activo');}else{cSt.textContent=m;var mapT={INHEAD:'In-Head \u2022 Polarity L + Haas + Wider',WIDE:'Wide \u2022 Estereo abierto sin invertir fase',CENTRO:'Centro Duro \u2022 Anti In-Head + Presencia',IZQ:'Izquierda Dura \u2022 Oido izquierdo',DER:'Derecha Dura \u2022 Oido derecho'};cInfo.textContent=mapT[m]||m;updPill(m,true);applyStance(m);}};window.__yexSetCounter=setCounterMode;rPane.querySelectorAll('.yr-cbtn').forEach(function(bt){bt.onclick=function(){setCounterMode(bt.dataset.cm);};});setTimeout(function(){setCounterMode(cMode);callSyncAO();},350);var evalAutoMulti=function(actList,foc){if(cMode==='PERSEGUIR'){if(!actList.length||!foc){cSt.textContent='PRS:WAIT';cInfo.textContent='Auto Perseguir \u2022 Esperando enemigo...';updPill('PRS:WAIT',true);return;}var b=window.BienNodes,ctx=typeof C!=='undefined'?C.engineCtx:null;if(!b||!ctx)return;var t0=ctx.currentTime,sp=function(pr,v,tc){if(!pr)return;if(pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc||0.015);else pr.value=v;};var ex=(typeof P!=='undefined'&&P.aoAggro==='Extrema');if(b.mic3DInput&&b.mic3DBypass){sp(b.mic3DInput.gain,0);sp(b.mic3DBypass.gain,1);}if(b.outRouter){b.outRouter.gLL.gain.value=1;b.outRouter.gLR.gain.value=0;b.outRouter.gRL.gain.value=0;b.outRouter.gRR.gain.value=1;}if(window.PaniNodes&&window.PaniNodes.router){var prt=window.PaniNodes.router;prt.gLL.gain.value=1;prt.gLR.gain.value=0;prt.gRL.gain.value=0;prt.gRR.gain.value=1;}var fx=b.micStereoFX,pol=window.PaniNodes&&window.PaniNodes.polarityNode;var px=Math.max(-1,Math.min(1,foc.panX*(ex?1.25:1.05)));var isInv=(foc.mode==='FASE INV'||foc.corr<-0.35),isHaas=(Math.abs(foc.haasMs)>=0.4),isWide=(foc.width>=30&&!isInv);sp(b.micPan&&b.micPan.pan,px,0.015);sp(b.inHeadBase&&b.inHeadBase.offset,px*(ex?0.85:0.6),0.015);if(fx){var wAmt=isInv?(ex?0.82:0.65):(isWide?Math.min(0.9,(foc.width/100)*(ex?1.05:0.85)):0);sp(fx.sDecorr&&fx.sDecorr.delayTime,isInv?0.016:0.014,0.02);sp(fx.wideL&&fx.wideL.gain,wAmt,0.02);sp(fx.wideR&&fx.wideR.gain,-wAmt,0.02);if(isHaas){var hSec=Math.min(0.012,Math.abs(foc.haasMs)/1000);if(foc.haasMs>0){sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,hSec);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,0);sp(fx.qhWetR&&fx.qhWetR.gain,1);}else{sp(fx.qhDelayL&&fx.qhDelayL.delayTime,hSec);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,0);sp(fx.qhWetL&&fx.qhWetL.gain,1);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}}else{sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}}if(pol&&pol.port)pol.port.postMessage(isInv?{gL:-1,gR:1}:{gL:1,gR:1});extraCut=ex?3.5:2.0;extraSide=isWide?(ex?0.25:0.15):0;callSyncAO();window.__yexCounterActiveStance='PERSEGUIR';var pPct=Math.round(Math.abs(px)*100),sLbl=pPct<8?'C':((px<0?'L':'R')+pPct+'%'),mLbl=isInv?'IN-HEAD':(isHaas?('HAAS '+sLbl):(isWide?('WIDE '+sLbl):sLbl));cSt.textContent='PRS:'+mLbl;cInfo.textContent='Persiguiendo '+foc.tag+(foc.name?' ('+foc.name+')':'')+' \u2192 '+mLbl;updPill('PRS:'+sLbl,true);return;}if(cMode!=='AUTO'&&cMode!=='EVADIR')return;if(!actList.length||!foc)return;var spd=(typeof P!=='undefined'&&P.aoSpeed)||'Normal';var needN=spd==='Rapida'?2:(spd==='Estable'?7:4);var waitMs=spd==='Rapida'?350:(spd==='Estable'?1200:750);var isMonoNet=(typeof NET!=='undefined'&&NET.status==='bad');var rec='INHEAD',why='';var multi=(!lockedId&&actList.length>=2);if(isMonoNet){rec='CENTRO';why='Seguro SDP MONO \u2192 Centro (sin cancelacion)';}else if(cMode==='EVADIR'){var nL=0,nR=0;for(var e0=0;e0<actList.length;e0++){if(actList[e0].panX<-0.12)nL++;else if(actList[e0].panX>0.12)nR++;}if(multi&&nL>0&&nR===0){rec='DER';why=actList.length+' enemigos a IZQ \u2192 Oido DER libre';}else if(multi&&nR>0&&nL===0){rec='IZQ';why=actList.length+' enemigos a DER \u2192 Oido IZQ libre';}else if(multi&&nL>0&&nR>0){rec='CENTRO';why=actList.length+' enemigos (IZQ+DER) \u2192 Centro';}else if(foc.panX<-0.10){rec='DER';why='Evadir '+foc.tag+' IZQ ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 DER';}else if(foc.panX>0.10){rec='IZQ';why='Evadir '+foc.tag+' DER ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 IZQ';}else{rec='INHEAD';why=foc.tag+' centro \u2192 Envolver In-Head';}}else if(multi){var cL=0,cR=0,cC=0;for(var e1=0;e1<actList.length;e1++){var ex=actList[e1];if(ex.mode==='SOLO IZQ'||ex.panX<-0.16)cL++;else if(ex.mode==='SOLO DER'||ex.panX>0.16)cR++;else cC++;}if(cL>0&&cR===0&&cC===0){rec='DER';why=actList.length+' enemigos IZQ \u2192 Oido DER libre';}else if(cR>0&&cL===0&&cC===0){rec='IZQ';why=actList.length+' enemigos DER \u2192 Oido IZQ libre';}else if(cL>0&&cR>0&&cC===0){rec='CENTRO';why=actList.length+' enemigos (IZQ+DER) \u2192 Cortar Centro';}else if(cL>0&&cR>0&&cC>0){rec='INHEAD';why=actList.length+' enemigos (caos) \u2192 Envolver In-Head';}else if(foc.mode==='SOLO IZQ'||foc.panX<-0.16){rec='DER';why=foc.tag+' (+'+(actList.length-1)+') IZQ \u2192 Oido DER';}else if(foc.mode==='SOLO DER'||foc.panX>0.16){rec='IZQ';why=foc.tag+' (+'+(actList.length-1)+') DER \u2192 Oido IZQ';}else if(foc.mode==='FASE INV'||foc.corr<-0.35){rec='CENTRO';why=foc.tag+' IN-HEAD \u2192 Cortar Centro';}else{rec='INHEAD';why=actList.length+' enemigos MONO \u2192 Envolver In-Head';}}else{var pf=lockedId?('['+foc.tag+'] '):(foc.tag+' ');panHist.push(foc.panX);if(panHist.length>14)panHist.shift();var isOsc=false;if(panHist.length>=10){var mn=1,mx=-1,trv=0;for(var h=0;h<panHist.length;h++){if(panHist[h]<mn)mn=panHist[h];if(panHist[h]>mx)mx=panHist[h];if(h>0)trv+=Math.abs(panHist[h]-panHist[h-1]);}if((mx-mn)>0.52&&trv>1.55)isOsc=true;}if(foc.mode==='SOLO IZQ'||foc.panX<-0.16){rec='DER';why=pf+'IZQ ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 DER libre';}else if(foc.mode==='SOLO DER'||foc.panX>0.16){rec='IZQ';why=pf+'DER ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 IZQ libre';}else if(foc.mode==='FASE INV'||foc.corr<-0.35){rec='CENTRO';why=pf+'IN-HEAD \u2192 Cortar al Centro';}else if(isOsc){rec='INHEAD';why=pf+'rebotando \u2192 Ancla In-Head';}else if(Math.abs(foc.haasMs)>=0.75){if(foc.haasMs>0){rec='DER';why=pf+'Haas IZQ ('+foc.haasMs.toFixed(1)+'ms) \u2192 DER seco';}else{rec='IZQ';why=pf+'Haas DER ('+Math.abs(foc.haasMs).toFixed(1)+'ms) \u2192 IZQ seco';}}else if(foc.mode==='ESTEREO'&&foc.width>=38&&foc.corr<0.75){rec='CENTRO';why=pf+'Estereo abierto \u2192 Centro duro';}else{rec='INHEAD';why=pf+'MONO \u2192 Envolver In-Head';}}if(rec===candAutoSt)candAutoN++;else{candAutoSt=rec;candAutoN=1;}var now=performance.now();if(rec!==curAutoSt&&candAutoN>=needN&&(now-lastSwitchT)>waitMs){curAutoSt=rec;lastSwitchT=now;applyStance(curAutoSt);pushLog('AI:'+curAutoSt,why);}else if(window.__yexCounterActiveStance!==curAutoSt){applyStance(curAutoSt);}var tag=(cMode==='EVADIR'?'EV:':'AI:')+curAutoSt;cSt.textContent=tag;cInfo.textContent=why;updPill(tag,true);};var tmpL=new Float32Array(1024),tmpR=new Float32Array(1024),focL=new Float32Array(1024),focR=new Float32Array(1024),tmpFL=new Float32Array(512),tmpFR=new Float32Array(512);var runAutoEq=function(focTrack,focEn){var useEq=(typeof P==='undefined'||P.aoAutoEq!==false)&&(typeof P==='undefined'||P.antiOvertalk!==false);var tgtHz=3000;if(useEq&&focEn&&focEn.active&&focTrack&&focTrack.anL&&focTrack.anR){focTrack.anL.getFloatFrequencyData(tmpFL);focTrack.anR.getFloatFrequencyData(tmpFR);var sr=focTrack.ctx?focTrack.ctx.sampleRate:48000,bHz=sr/1024;var avgB=function(f0,f1){var i0=Math.max(1,Math.round(f0/bHz)),i1=Math.min(510,Math.round(f1/bHz)),s=0,n=0;for(var i=i0;i<=i1;i++){s+=0.5*(tmpFL[i]+tmpFR[i]);n++;}return n?s/n:-95;};var bLo=avgB(320,980)-4,bMd=avgB(980,2450)+2,bHi=avgB(2450,5200)+7;if(bHi>=bMd&&bHi>=bLo)tgtHz=1950;else if(bMd>=bLo)tgtHz=3650;else tgtHz=2850;}curEqHz+=0.18*(tgtHz-curEqHz);if(typeof C!=='undefined'&&C.antiCutPres&&C.engineCtx)C.antiCutPres.frequency.setTargetAtTime(curEqHz,C.engineCtx.currentTime,0.04);};var ensureSelfRig=function(){var bn=window.BienNodes;var ctx=window.DiscordContext||(typeof C!=='undefined'?C.engineCtx:null);if(!bn||!ctx)return null;var tap=bn._finalTap||bn._force2chNode||bn.finalGain;if(!tap)return null;var rg=window.__yexSelfRig;if(rg&&rg.tap===tap&&rg.ctx===ctx)return rg;if(rg){try{rg.tap.disconnect(rg.bus);}catch(_){}try{rg.bus.disconnect();rg.split.disconnect();}catch(_){}}try{var bus=ctx.createGain();bus.channelCount=2;bus.channelCountMode='explicit';bus.channelInterpretation='speakers';var split=ctx.createChannelSplitter(2);var anL=ctx.createAnalyser();var anR=ctx.createAnalyser();anL.fftSize=1024;anR.fftSize=1024;anL.smoothingTimeConstant=0.35;anR.smoothingTimeConstant=0.35;tap.connect(bus);bus.connect(split);split.connect(anL,0);split.connect(anR,1);rg={ctx:ctx,tap:tap,bus:bus,split:split,anL:anL,anR:anR};window.__yexSelfRig=rg;callSyncAO();return rg;}catch(_){return null;}};var mkState=function(ownBuf){return{tL:ownBuf?new Float32Array(1024):null,tR:ownBuf?new Float32Array(1024):null,smX:0,smY:0,smSRat:0,smCorr:1,smIld:0,smHaas:0,smDbL:-96,smDbR:-96,smDb:-96,curMode:'SILENCIO',curCls:'sl',candMode:'SILENCIO',candN:0,silN:9,haasN:0,lastDir:'SILENCIO',lastAx:'EJE: CENTRO',tr:[],lastAct:0,_ht:0,_lH:0};};var stMe=mkState(true);var analyzeOne=function(rig,stB,isSelf,noH,keepWave){var defAx=isSelf?'Y:CENTRO \u2022 Z:CENTRO':'2D (L/R)';var bL=stB.tL||tmpL,bR=stB.tR||tmpR;var out={active:false,dbL:-96,dbR:-96,db:-96,panX:0,y:0,haasMs:0,width:0,corr:0,mode:'SILENCIO',cls:'sl',dir:'SILENCIO',ax:defAx,tL:bL,tR:bR};if(!rig||!rig.anL||!rig.anR)return out;var sr=rig.ctx?rig.ctx.sampleRate:48000;rig.anL.getFloatTimeDomainData(bL);rig.anR.getFloatTimeDomainData(bR);var N=1024,sL=0,sR=0,sLR=0,sM=0,sS=0;for(var i=0;i<N;i+=2){var l=bL[i],r=bR[i];sL+=l*l;sR+=r*r;sLR+=l*r;var m=0.5*(l+r),d=0.5*(l-r);sM+=m*m;sS+=d*d;}var inv=1/512,rL=Math.sqrt(sL*inv),rR=Math.sqrt(sR*inv),rTot=Math.sqrt(0.5*(sL+sR)*inv);var dbL=rL>1e-6?20*Math.log10(rL):-96,dbR=rR>1e-6?20*Math.log10(rR):-96,db=rTot>1e-6?20*Math.log10(rTot):-96;if(db<=-50){stB.silN++;stB.smDbL=Math.max(-96,stB.smDbL-4);stB.smDbR=Math.max(-96,stB.smDbR-4);stB.smDb=Math.max(-96,stB.smDb-4);if(stB.silN>=7){stB.smX*=0.8;stB.smY*=0.8;stB.smSRat*=0.7;stB.smHaas*=0.5;stB.haasN=0;stB.curMode='SILENCIO';stB.curCls='sl';stB.candMode='SILENCIO';stB.candN=0;out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.dir=stB.lastDir;return out;}out.active=true;out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.y=stB.smY;out.haasMs=stB.haasN>=2?stB.smHaas:0;out.width=Math.min(100,Math.round(stB.smSRat*200));out.corr=stB.smCorr;out.mode=stB.curMode;out.cls=stB.curCls;out.dir=stB.lastDir;out.ax=stB.lastAx;return out;}stB.silN=0;stB.lastAct=performance.now();out.active=true;stB.smDbL=stB.smDbL<-88?dbL:(stB.smDbL+0.35*(dbL-stB.smDbL));stB.smDbR=stB.smDbR<-88?dbR:(stB.smDbR+0.35*(dbR-stB.smDbR));stB.smDb=stB.smDb<-88?db:(stB.smDb+0.35*(db-stB.smDb));var den=Math.sqrt(sL*sR);var corr=den>1e-9?Math.max(-1,Math.min(1,sLR/den)):0;var ildX=(rR-rL)/(rL+rR+1e-9);var rM=Math.sqrt(sM*inv),rS=Math.sqrt(sS*inv);var sRat=rS/(rM+rS+1e-9);stB.smCorr+=0.24*(corr-stB.smCorr);stB.smIld+=0.28*(ildX-stB.smIld);stB.smSRat+=0.22*(sRat-stB.smSRat);var haasMs=stB._lH||0;stB._ht=(stB._ht+1)&1;if(!noH&&rL>0.002&&rR>0.002&&sRat>0.045){if(stB._ht===0){haasMs=0;var maxLg=Math.min(420,Math.round(sr*0.0095)),bLg=0,bC=corr;for(var lg=-maxLg;lg<=maxLg;lg+=12){var num=0,e1=0,e2=0,i0=lg<0?-lg:0,i1=lg>0?N-lg:N;for(var j=i0;j<i1;j+=6){var a=bL[j],b=bR[j+lg];num+=a*b;e1+=a*a;e2+=b*b;}var c=num/Math.sqrt(e1*e2+1e-9);if(c>bC){bC=c;bLg=lg;}}var f0=Math.max(-maxLg,bLg-10),f1=Math.min(maxLg,bLg+10),bLg2=bLg,bC2=bC;for(var lg2=f0;lg2<=f1;lg2+=2){var num2=0,e12=0,e22=0,j0=lg2<0?-lg2:0,j1=lg2>0?N-lg2:N;for(var j2=j0;j2<j1;j2+=3){var a2=bL[j2],b2=bR[j2+lg2];num2+=a2*b2;e12+=a2*a2;e22+=b2*b2;}var c2=num2/Math.sqrt(e12*e22+1e-9);if(c2>bC2){bC2=c2;bLg2=lg2;}}if(bC2>0.65&&bC2>corr+0.14&&Math.abs(bLg2)>=3)haasMs=(bLg2/sr)*1000;stB._lH=haasMs;}}else if(noH||sRat<=0.045){haasMs=0;stB._lH=0;}if(Math.abs(haasMs)>=0.25){stB.haasN=Math.min(6,stB.haasN+1);stB.smHaas+=0.35*(haasMs-stB.smHaas);}else{stB.haasN=Math.max(0,stB.haasN-1);if(stB.haasN===0)stB.smHaas*=0.55;}var effHaas=stB.haasN>=2?stB.smHaas:0;var itdX=Math.abs(effHaas)>=0.3?Math.max(-0.85,Math.min(0.85,-effHaas/6)):0;var cleanIld=Math.abs(stB.smIld)<0.04?0:stB.smIld;var panX=Math.max(-1,Math.min(1,cleanIld+(1-Math.abs(cleanIld))*itdX*0.72));var rawMode=stB.curMode,rawCls=stB.curCls;if(stB.smDbL-stB.smDbR>18){rawMode='SOLO IZQ';rawCls='mn';}else if(stB.smDbR-stB.smDbL>18){rawMode='SOLO DER';rawCls='mn';}else if(stB.smCorr<-0.45){rawMode='FASE INV';rawCls='ph';}else if(Math.abs(effHaas)>=0.35){rawMode='ESTEREO';rawCls='st';}else if(stB.smSRat<0.042&&Math.abs(stB.smIld)<0.055){rawMode='MONO';rawCls='mn';}else if(stB.smCorr>0.935&&Math.abs(stB.smIld)>=0.055){rawMode='PAN MONO';rawCls='mn';}else if(stB.smSRat>=0.058&&stB.smCorr<=0.935){rawMode='ESTEREO';rawCls='st';}else if(rawMode==='SILENCIO'){rawMode=Math.abs(stB.smIld)>=0.055?'PAN MONO':'MONO';rawCls='mn';}if(rawMode===stB.candMode)stB.candN++;else{stB.candMode=rawMode;stB.candN=1;}if(stB.curMode==='SILENCIO'||stB.candN>=3){stB.curMode=rawMode;stB.curCls=rawCls;}var yVal=0,yTxt='CENTRO';if(isSelf&&typeof P!=='undefined'){if(cMode==='OFF'){var ep=1+(P.micCombinePos?0.35:0);var yL=(P.micPosY||0)*ep+(P.micAutoPan?Math.sin(performance.now()*0.001*6.283185*(P.micYModSpeed||0.5))*Math.min(P.micYMod||0,5):0);var zL=(P.micPosZ||0)*ep;yVal=Math.max(-1,Math.min(1,yL/10));yTxt=yVal>0.12?'ARRIBA':(yVal<-0.12?'ABAJO':'CENTRO');var zTxt=zL>0.5?'FRENTE':(zL<-0.5?'ATRAS':'CENTRO');out.ax='Y:'+yTxt+' \u2022 Z:'+zTxt;}else{out.ax='COUNTER: '+(window.__yexCounterActiveStance||cMode);}}else{yVal=0;yTxt='CENTRO';var dist=db>-14?'CERCA':(db>-28?'MEDIO':'LEJOS');out.ax='2D (L/R) \u2022 '+dist;}stB.smX+=0.32*(panX-stB.smX);if(Math.abs(stB.smX)<0.025&&panX===0)stB.smX=0;stB.smY+=0.25*(yVal-stB.smY);var hTxt=stB.smX<-0.72?'IZQ EXTREMA':(stB.smX<-0.12?'IZQUIERDA':(stB.smX>0.72?'DER EXTREMA':(stB.smX>0.12?'DERECHA':'CENTRO')));var dir=(yTxt==='CENTRO')?hTxt:(hTxt==='CENTRO'?yTxt:(hTxt+' \u2022 '+yTxt));stB.lastDir=dir;stB.lastAx=out.ax;if(keepWave){focL.set(bL);focR.set(bR);}out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.y=stB.smY;out.haasMs=effHaas;out.width=Math.min(100,Math.round(stB.smSRat*200));out.corr=stB.smCorr;out.mode=stB.curMode;out.cls=stB.curCls;out.dir=dir;return out;};var scanEnemies=function(noH){var rg=window.__yexEnemyRig;var act=[],vis=[],foc=null,focTk=null,totN=0;if(!rg||!rg.tracks)return{act:act,vis:vis,foc:null,focTk:null,totN:0};var now=performance.now(),ks=Object.keys(rg.tracks);for(var k=0;k<ks.length;k++){var id=ks[k],tk=rg.tracks[id];if(!tk||!tk.track||tk.track.readyState==='ended'){delete rg.tracks[id];delete enStates[id];continue;}totN++;var stB=enStates[id];if(!stB){stB=mkState(false);enStates[id]=stB;}var ci=((tk.num||1)-1)%EN_COLS.length;var d=analyzeOne(tk,stB,false,noH,false);d.id=id;d.num=tk.num||1;d.tag=tk.tag||('E'+d.num);d.name=resolveName(tk);d.col=EN_COLS[ci][0];d.glow=EN_COLS[ci][1];d.tr=stB.tr;d.tk=tk;d.recent=(!d.active&&(now-stB.lastAct)<2400);if(d.active)act.push(d);if(d.active||d.recent)vis.push(d);}Object.keys(enStates).forEach(function(id){if(!rg.tracks[id])delete enStates[id];});vis.sort(function(a,b){if(a.id===lockedId)return -1;if(b.id===lockedId)return 1;if(a.active!==b.active)return a.active?-1:1;return b.db-a.db;});if(vis.length>6)vis.length=6;if(lockedId){for(var m=0;m<act.length;m++){if(act[m].id===lockedId){foc=act[m];focTk=act[m].tk;break;}}}if(!foc&&act.length){act.sort(function(a,b){return b.db-a.db;});foc=act[0];focTk=act[0].tk;}if(focTk&&focTk.anL&&focTk.anR&&showVec){focTk.anL.getFloatTimeDomainData(focL);focTk.anR.getFloatTimeDomainData(focR);}return{act:act,vis:vis,foc:foc,focTk:focTk,totN:totN};};var getOrMakeRow=function(d){var row=enRows[d.id];if(row)return row;var el=document.createElement('div');el.className='yr-erow';el.style.setProperty('--yr-c',d.col);el.innerHTML='<div class="yr-erow-top"><div class="yr-erow-id"><span class="yr-etag"></span><span class="yr-ename"></span><span class="yr-edir"></span></div><div class="yr-bdgs"><span class="yr-bdg sl"></span></div></div><div class="yr-bars"><div class="yr-brow"><span class="yr-blbl">L</span><div class="yr-btrk"><div class="yr-bfil"></div></div><span class="yr-bdb"></span></div><div class="yr-brow"><span class="yr-blbl">R</span><div class="yr-btrk"><div class="yr-bfil"></div></div><span class="yr-bdb"></span></div></div><div class="yr-emeta"><span></span><span></span></div>';el.onclick=function(){if(lockedId===d.id){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');}else{lockedId=d.id;eLockBtn.textContent='FIJADO: '+d.tag;eLockBtn.classList.add('on');pushLog('OBJ','Objetivo fijado en '+d.tag+(d.name?' ('+d.name+')':''));}};var bdg=el.querySelector('.yr-bdg'),fils=el.querySelectorAll('.yr-bfil'),dbs=el.querySelectorAll('.yr-bdb'),mts=el.querySelectorAll('.yr-emeta span');row={el:el,tag:el.querySelector('.yr-etag'),name:el.querySelector('.yr-ename'),dir:el.querySelector('.yr-edir'),bdg:bdg,bL:fils[0],bR:fils[1],dL:dbs[0],dR:dbs[1],m1:mts[0],m2:mts[1]};enRows[d.id]=row;return row;};var paintEnemyList=function(scan){var vis=scan.vis,actN=scan.act.length,totN=scan.totN;eTitEl.textContent='ENEMIGOS EN VIVO ('+actN+'/'+totN+')';eCntEl.textContent=actN+(actN===1?' ENEMIGO':' ENEMIGOS');if(lockedId&&!enStates[lockedId]){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');}var keep={};eEmptyEl.style.display=vis.length?'none':'block';if(!vis.length)eEmptyEl.textContent=totN?('Silencio \u2022 '+totN+' pista(s) WebRTC listas (toca un enemigo al hablar)'):'Esperando audio WebRTC (entra a voz tras activar el hook).';for(var i=0;i<vis.length;i++){var d=vis[i];keep[d.id]=true;var r=getOrMakeRow(d);r.el.classList.toggle('dim',!d.active);r.el.classList.toggle('lk',d.id===lockedId);r.tag.textContent=d.tag;r.name.textContent=d.name||'';r.name.style.display=d.name?'inline':'none';r.dir.textContent=d.dir;r.bdg.textContent=d.mode;r.bdg.className='yr-bdg '+d.cls;var pL=Math.max(0,Math.min(100,(d.dbL+60)/60*100)),pR=Math.max(0,Math.min(100,(d.dbR+60)/60*100));r.bL.style.width=pL.toFixed(0)+'\x25';r.bR.style.width=pR.toFixed(0)+'\x25';r.dL.textContent=d.dbL<=-90?'-inf':d.dbL.toFixed(0)+'dB';r.dR.textContent=d.dbR<=-90?'-inf':d.dbR.toFixed(0)+'dB';var pp=Math.round(Math.abs(d.panX)*100);var pStr=pp<4?'C 0\x25':((d.panX<0?'L ':'R ')+pp+'\x25');var hStr=Math.abs(d.haasMs)<0.3?'0ms':((d.haasMs>0?'L':'R')+Math.abs(d.haasMs).toFixed(1)+'ms');r.m1.textContent='PAN '+pStr+' \u2022 HAAS '+hStr+' \u2022 W '+d.width+'\x25';r.m2.textContent='F '+(d.corr>=0?'+':'')+d.corr.toFixed(2)+' \u2022 '+(d.db<=-90?'-inf':d.db.toFixed(0)+'dB');if(r.el.parentNode!==eListEl)eListEl.appendChild(r.el);}Object.keys(enRows).forEach(function(id){if(!keep[id]){if(enRows[id].el.parentNode)enRows[id].el.remove();delete enRows[id];}});};var el=function(id){return rPane.querySelector('\x23yr-'+id);};var uiMe={dir:el('me-dir'),mode:el('me-mode'),bL:el('me-bL'),bR:el('me-bR'),dL:el('me-dL'),dR:el('me-dR'),pan:el('me-pan'),haas:el('me-haas'),wid:el('me-wid'),cor:el('me-cor'),pdot:el('me-pdot'),ax:el('me-ax'),sdp:el('me-sdp')};var tNet=el('t-net'),tGr=el('t-gr'),tEq=el('t-eq'),vsSt=el('vsst'),vsMe=el('vsme');var paintMe=function(d){uiMe.dir.textContent=d.dir;uiMe.mode.textContent=d.mode;uiMe.mode.className='yr-bdg '+d.cls;var pL=Math.max(0,Math.min(100,(d.dbL+60)/60*100)),pR=Math.max(0,Math.min(100,(d.dbR+60)/60*100));uiMe.bL.style.width=pL.toFixed(0)+'\x25';uiMe.bR.style.width=pR.toFixed(0)+'\x25';uiMe.dL.textContent=d.dbL<=-90?'-inf':d.dbL.toFixed(0)+'dB';uiMe.dR.textContent=d.dbR<=-90?'-inf':d.dbR.toFixed(0)+'dB';var pp=Math.round(Math.abs(d.panX)*100);uiMe.pan.textContent=pp<4?'C 0\x25':((d.panX<0?'L ':'R ')+pp+'\x25');uiMe.haas.textContent=Math.abs(d.haasMs)<0.3?'0.0ms':((d.haasMs>0?'L ':'R ')+Math.abs(d.haasMs).toFixed(1)+'ms');uiMe.wid.textContent=d.width+'\x25';uiMe.cor.textContent=(d.corr>=0?'+':'')+d.corr.toFixed(2);uiMe.pdot.style.left=(((d.corr+1)*0.5)*100).toFixed(1)+'\x25';uiMe.ax.textContent=d.ax;};var paintVS=function(dMe,foc){vsEnEl.textContent=foc?(foc.tag+(foc.name?' '+foc.name:'')):'ENEMIGO';if(!dMe.active&&(!foc||!foc.active)){vsSt.textContent='EN ESPERA';vsSt.className='yr-vsst tie';vsMe.style.width='50\x25';return;}if(dMe.active&&(!foc||!foc.active)){vsSt.textContent='YO ACTIVO';vsSt.className='yr-vsst win';vsMe.style.width='82\x25';return;}if(!dMe.active&&foc&&foc.active){vsSt.textContent=foc.tag+' HABLA';vsSt.className='yr-vsst lose';vsMe.style.width='18\x25';return;}var diff=dMe.db-foc.db,pct=Math.max(8,Math.min(92,50+diff*3.2));vsMe.style.width=pct.toFixed(0)+'\x25';if(diff>1.5){vsSt.textContent='GANANDO +'+diff.toFixed(1)+' dB';vsSt.className='yr-vsst win';}else if(diff<-1.5){vsSt.textContent='PERDIENDO '+diff.toFixed(1)+' dB';vsSt.className='yr-vsst lose';}else{vsSt.textContent='EMPATE ('+(diff>=0?'+':'')+diff.toFixed(1)+' dB)';vsSt.className='yr-vsst tie';}};var prevBytes=0,prevTs=0,netKbps=0,netRtt=-1;var pollStats=function(){hookVoiceSsrc();if(typeof NET==='undefined'||!NET.pcs||!NET.pcs.length)return;var pc=NET.pcs[NET.pcs.length-1];if(!pc||pc.connectionState==='closed'||!pc.getStats)return;try{pc.getStats().then(function(rep){rep.forEach(function(r){if(r.type==='outbound-rtp'&&(r.kind==='audio'||r.mediaType==='audio')&&r.bytesSent!==undefined){if(prevTs&&r.timestamp>prevTs){var dt=r.timestamp-prevTs;if(dt>100)netKbps=Math.max(0,Math.min(999,Math.round(((r.bytesSent-prevBytes)*8)/dt)));}prevBytes=r.bytesSent;prevTs=r.timestamp;}else if(r.type==='candidate-pair'&&(r.state==='succeeded'||r.nominated)&&r.currentRoundTripTime!==undefined){netRtt=Math.round(r.currentRoundTripTime*1000);}});if(tNet)tNet.textContent=(netKbps?netKbps+'k':'--')+(netRtt>=0?' \u2022 '+netRtt+'ms':'');}).catch(function(){});}catch(_){}};var cvs=rPane.querySelector('\x23yr-cvs'),hint=rPane.querySelector('\x23yr-hint');var drawRadar=function(scan,dMe){var dpr=Math.min(1.5,window.devicePixelRatio||1);var W=cvs.clientWidth||280,H=cvs.clientHeight||184;if(cvs.width!==Math.round(W*dpr)||cvs.height!==Math.round(H*dpr)){cvs.width=Math.round(W*dpr);cvs.height=Math.round(H*dpr);}var c=cvs.getContext('2d');if(!c)return;c.setTransform(dpr,0,0,dpr,0,0);c.clearRect(0,0,W,H);var cx=W*0.5,cy=H*0.52,R=Math.min(W*0.39,H*0.39);var gk=W+'x'+H+'x'+dpr;if(cvs._gk!==gk){cvs._gk=gk;var gc=cvs._gc||document.createElement('canvas');gc.width=cvs.width;gc.height=cvs.height;var g2=gc.getContext('2d');g2.setTransform(dpr,0,0,dpr,0,0);var bg=g2.createRadialGradient(cx,cy,4,cx,cy,R*1.15);bg.addColorStop(0,'rgba(255,255,255,0.05)');bg.addColorStop(1,'rgba(0,0,0,0.0)');g2.fillStyle=bg;g2.beginPath();g2.arc(cx,cy,R*1.08,0,6.2832);g2.fill();g2.strokeStyle='rgba(255,255,255,0.10)';g2.lineWidth=1;[0.33,0.66,1].forEach(function(f){g2.beginPath();g2.arc(cx,cy,R*f,0,6.2832);g2.stroke();});g2.beginPath();g2.moveTo(cx-R,cy);g2.lineTo(cx+R,cy);g2.moveTo(cx,cy-R);g2.lineTo(cx,cy+R);g2.stroke();g2.strokeStyle='rgba(255,255,255,0.05)';var dg=R*0.7071;g2.beginPath();g2.moveTo(cx-dg,cy-dg);g2.lineTo(cx+dg,cy+dg);g2.moveTo(cx+dg,cy-dg);g2.lineTo(cx-dg,cy+dg);g2.stroke();g2.fillStyle='rgba(255,255,255,0.45)';g2.font='700 8px -apple-system,sans-serif';g2.textAlign='center';g2.fillText('ARRIBA',cx,cy-R-5);g2.fillText('ABAJO',cx,cy+R+11);g2.textAlign='right';g2.fillText('IZQ',cx-R-6,cy+3);g2.textAlign='left';g2.fillText('DER',cx+R+6,cy+3);cvs._gc=gc;}if(cvs._gc)c.drawImage(cvs._gc,0,0,W,H);if(showVec){var drawV=function(bL,bR,col){c.strokeStyle=col;c.lineWidth=1.1;c.beginPath();for(var i=0;i<512;i+=8){var l=bL[i],r=bR[i];var vx=Math.max(-1,Math.min(1,(r-l)*1.8)),vy=Math.max(-1,Math.min(1,(l+r)*1.1));var px=cx+vx*R*0.88,py=cy-vy*R*0.88;if(i===0)c.moveTo(px,py);else c.lineTo(px,py);}c.stroke();};if(scan.foc&&scan.foc.active)drawV(focL,focR,'rgba(255,62,108,0.28)');if(dMe.active)drawV(dMe.tL,dMe.tR,'rgba(0,224,255,0.30)');}var placedX=[];for(var e=0;e<scan.act.length;e++){var en=scan.act[e];var bx=cx+en.panX*R*0.90,by=cy;var colCnt=0;for(var p0=0;p0<placedX.length;p0++){if(Math.abs(placedX[p0]-bx)<18)colCnt++;}placedX.push(bx);if(colCnt>0)by+=((colCnt&1)?-1:1)*Math.ceil(colCnt*0.5)*7;en.tr.push({x:bx,y:by});if(en.tr.length>14)en.tr.shift();for(var t=1;t<en.tr.length;t++){c.strokeStyle=en.glow;c.globalAlpha=(t/en.tr.length)*0.45;c.lineWidth=1.8;c.beginPath();c.moveTo(en.tr[t-1].x,en.tr[t-1].y);c.lineTo(en.tr[t].x,en.tr[t].y);c.stroke();}c.globalAlpha=1;if(en.width>14){var sw=Math.min(R*0.62,(en.width/100)*R*0.52);c.strokeStyle=en.col;c.globalAlpha=0.35;c.lineWidth=3;c.beginPath();c.moveTo(bx-sw,by);c.lineTo(bx+sw,by);c.stroke();c.globalAlpha=1;}c.setLineDash([3,3]);c.strokeStyle=en.glow;c.lineWidth=1;c.beginPath();c.moveTo(cx,cy);c.lineTo(bx,by);c.stroke();c.setLineDash([]);c.fillStyle=en.glow;c.beginPath();c.arc(bx,by,10,0,6.2832);c.fill();c.strokeStyle=en.col;c.lineWidth=1.5;c.beginPath();c.arc(bx,by,7,0,6.2832);c.stroke();if(scan.foc&&en.id===scan.foc.id){c.strokeStyle='rgba(255,255,255,0.75)';c.lineWidth=1;c.beginPath();c.arc(bx,by,11.5,0,6.2832);c.stroke();}c.fillStyle=en.col;c.beginPath();c.arc(bx,by,3.4,0,6.2832);c.fill();c.fillStyle='rgba(255,255,255,0.95)';c.font='800 8px -apple-system,sans-serif';c.textAlign='center';c.fillText(en.tag,bx,by-11-(colCnt*8));}if(dMe.active){var mx=cx+dMe.panX*R*0.92,my=cy-dMe.y*R*0.88;trMe.push({x:mx,y:my});if(trMe.length>14)trMe.shift();for(var t2=1;t2<trMe.length;t2++){c.strokeStyle='rgba(0,224,255,0.22)';c.globalAlpha=(t2/trMe.length)*0.45;c.lineWidth=2;c.beginPath();c.moveTo(trMe[t2-1].x,trMe[t2-1].y);c.lineTo(trMe[t2].x,trMe[t2].y);c.stroke();}c.globalAlpha=1;if(dMe.width>14){var sw2=Math.min(R*0.65,(dMe.width/100)*R*0.55);c.strokeStyle='rgb(0,224,255)';c.globalAlpha=0.35;c.lineWidth=3;c.beginPath();c.moveTo(mx-sw2,my);c.lineTo(mx+sw2,my);c.stroke();c.globalAlpha=1;}c.setLineDash([3,3]);c.strokeStyle='rgba(0,224,255,0.24)';c.lineWidth=1;c.beginPath();c.moveTo(cx,cy);c.lineTo(mx,my);c.stroke();c.setLineDash([]);c.fillStyle='rgba(0,224,255,0.22)';c.beginPath();c.arc(mx,my,11,0,6.2832);c.fill();c.strokeStyle='rgb(0,224,255)';c.lineWidth=1.5;c.beginPath();c.arc(mx,my,7.5,0,6.2832);c.stroke();c.fillStyle='rgb(0,224,255)';c.beginPath();c.arc(mx,my,3.6,0,6.2832);c.fill();c.fillStyle='rgba(255,255,255,0.95)';c.font='800 8.5px -apple-system,sans-serif';c.textAlign='center';c.fillText('YO',mx,my+19);}else if(trMe.length){trMe.shift();}};var rafId=0,lastT=0,lastDraw=0;var startRadar=function(){if(!rafId&&!window.__yex_killed)rafId=requestAnimationFrame(loop);};var loop=function(now){if(window.__yex_killed||document.hidden||window.__landerStealthVisible===false||root.classList.contains('ym-min')||!rPane.classList.contains('on')){rafId=0;return;}rafId=requestAnimationFrame(loop);if(now-lastT<65)return;lastT=now;lastDraw=now;bindGR();hookVoiceSsrc();var sRig=ensureSelfRig();var scan=scanEnemies(false);var dMe=analyzeOne(sRig,stMe,true,false,false);runAutoEq(scan.focTk,scan.foc);evalAutoMulti(scan.act,scan.foc);paintEnemyList(scan);paintMe(dMe);paintVS(dMe,scan.foc);if(tGr)tGr.textContent=liveGR.toFixed(1)+' dB';if(tEq)tEq.textContent=(curEqHz/1000).toFixed(1)+' kHz';if(typeof NET!=='undefined'){if(NET.status==='ok'){uiMe.sdp.textContent='SDP ST';uiMe.sdp.className='yr-bdg st';}else if(NET.status==='bad'){uiMe.sdp.textContent='SDP MONO';uiMe.sdp.className='yr-bdg ph';}else{uiMe.sdp.textContent='SIN RED';uiMe.sdp.className='yr-bdg sl';}}hint.textContent=scan.totN?('Multi-Radar: '+scan.act.length+' hablando / '+scan.totN+' en sala \u2022 APEX '+(cAoOn.checked?'ON':'OFF')):'Esperando audio WebRTC (entra a voz tras activar el hook).';drawRadar(scan,dMe);};if(rPane.classList.contains('on'))startRadar();rTab.addEventListener('click',startRadar);var _pe=root.querySelector('\x23ym-p-exp');if(_pe)_pe.addEventListener('click',function(){setTimeout(startRadar,40);});document.addEventListener('visibilitychange',function(){if(!document.hidden)startRadar();});if(window.__yexAutoTick)clearInterval(window.__yexAutoTick);if(window.__landerHookUIMode!=="stealth-ui")window.__yexAutoTick=setInterval(function(){if(window.__yex_killed){clearInterval(window.__yexAutoTick);window.__yexAutoTick=null;return;}if(document.hidden)return;var nA=(cMode==='AUTO'||cMode==='EVADIR'||cMode==='PERSEGUIR'),nE=(typeof P==='undefined'||P.aoAutoEq!==false)&&(typeof P==='undefined'||P.antiOvertalk!==false);if(!nA&&!nE)return;if((performance.now()-lastDraw)>190){var eRig=window.__yexEnemyRig||null;if(eRig&&eRig.tracks&&Object.keys(eRig.tracks).length){var sc=scanEnemies(!nA);if(nE)runAutoEq(sc.focTk,sc.foc);if(nA)evalAutoMulti(sc.act,sc.foc);}}},150);if(window.__yexBoostTick)clearInterval(window.__yexBoostTick);if(window.__landerHookUIMode!=="stealth-ui")window.__yexBoostTick=setInterval(function(){if(window.__yex_killed){clearInterval(window.__yexBoostTick);window.__yexBoostTick=null;return;}if(typeof P!=='undefined'&&P.antiOvertalk)boostSenders();if(!document.hidden&&!root.classList.contains('ym-min')&&rPane.classList.contains('on'))pollStats();},4500);var prevStop=window.__yexBgStop;window.__yexBgStop=function(){if(rafId){cancelAnimationFrame(rafId);rafId=0;}if(window.__yexAutoTick){clearInterval(window.__yexAutoTick);window.__yexAutoTick=null;}if(window.__yexBoostTick){clearInterval(window.__yexBoostTick);window.__yexBoostTick=null;}if(window.__yexOppLoop){clearInterval(window.__yexOppLoop);window.__yexOppLoop=null;}var rg=window.__yexEnemyRig;if(rg&&rg.tracks){Object.keys(rg.tracks).forEach(function(k){var t=rg.tracks[k];try{t.src.disconnect();t.up.disconnect();if(t.sp)t.sp.disconnect();t.el.pause();t.el.srcObject=null;t.el.remove();}catch(_){}});rg.tracks={};}var sr2=window.__yexSelfRig;if(sr2){try{sr2.tap.disconnect(sr2.bus);sr2.bus.disconnect();sr2.split.disconnect();}catch(_){}window.__yexSelfRig=null;}var pcEl=document.getElementById('ym-pcnt');if(pcEl)pcEl.remove();var rc=document.getElementById('yex-radar-css');if(rc)rc.remove();window.__yexRadarInit=false;if(prevStop)try{prevStop();}catch(_){}};})();}catch(e){yexErr('radar',e);}try{(function __yexGainEngine(){if(window.__yexGainInit)return;window.__yexGainInit=true;var syncInp=function(id,val){var el=document.getElementById(id);if(!el)return;if(el.type==='checkbox'){el.checked=!!val;return;}el.value=val;try{el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');}catch(_){}};try{if(!localStorage.getItem('yex_clean_v4')){P.antiOvertalk=false;P.loudMax=false;if(P.loudDrive===24)P.loudDrive=80;if(P.aoSide===1.15)P.aoSide=1.0;syncInp('yr-aoOn',false);syncInp('loudMax',false);syncInp('loudDrive',P.loudDrive);C.saveParams();localStorage.setItem('yex_clean_v4','1');if(window.__yexSyncAO)window.__yexSyncAO();}}catch(_){}var fmtOne=function(id){var el=document.getElementById(id),vl=document.getElementById('v-'+id);if(!el||!vl)return;var v=parseFloat(el.value);if(isNaN(v))return;var sg=v>0?'+':'';if(id==='gain'||id==='eqBody'||id==='eqMud'||id==='eqPresence'||id==='eqBite'||id==='bassGain'||id==='trebleGain')vl.textContent=sg+v.toFixed(1)+' dB';else if(id==='loudDrive'||id==='loudPres'||id==='mp3DbBoost'||id==='krystalDrive'||id==='micReverbCounterThreshold')vl.textContent=sg+Math.round(v)+' dB';else if(id==='krystalMix')vl.textContent='+'+(v*15).toFixed(1)+' dB';else if(id==='loudHP'||id==='krystalTone'||id==='krystalWTone')vl.textContent=Math.round(v)+' Hz';};var fmtAll=function(){['gain','loudDrive','loudPres','loudHP','mp3DbBoost','eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain','krystalDrive','krystalTone','krystalMix','krystalWTone','micReverbCounterThreshold'].forEach(fmtOne);};var rootEl=document.getElementById('yex-root');if(rootEl){var onEv=function(e){if(e.target&&e.target.id)setTimeout(function(){fmtOne(e.target.id);},2);};rootEl.addEventListener('input',onEv);rootEl.addEventListener('change',onEv);}var bP2=document.getElementById('btnPreset2');if(bP2)bP2.addEventListener('click',function(){setTimeout(fmtAll,15);});setTimeout(fmtAll,50);var rewireOut=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||!b.dest)return;if(b._gainFixWired)return;var lastNode=C._force2chNode||C.stereoMaxNode||C.finalGain;if(!lastNode)return;b._gainFixWired=true;var postAtten=ctx.createGain();postAtten.channelCount=2;postAtten.channelCountMode='explicit';postAtten.channelInterpretation='speakers';postAtten.gain.value=1;try{lastNode.disconnect(b.dest);}catch(_){}if(C.discordInputVolGain){try{lastNode.disconnect(C.discordInputVolGain);}catch(_){}try{C.discordInputVolGain.disconnect(b.dest);}catch(_){}}else{C.discordInputVolGain=ctx.createGain();C.discordInputVolGain.channelCount=2;C.discordInputVolGain.channelCountMode='explicit';C.discordInputVolGain.channelInterpretation='speakers';}var initV=(typeof window.__landerDiscordInputVol==='number'&&isFinite(window.__landerDiscordInputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordInputVol)):1.0;C.discordInputVolGain.gain.value=(initV<=0.004)?0:initV;lastNode.connect(postAtten);postAtten.connect(C.discordInputVolGain);C.discordInputVolGain.connect(C._masterOutBus||b.dest);C._postAtten=postAtten;b.discordInputVolGain=C.discordInputVolGain;b._finalTap=C.discordInputVolGain;if(!C._masterOutBus){if(C.selfMonitorGain){try{C.selfMonitorGain.gain.value=0;C.selfMonitorGain.disconnect();}catch(_){}}var newMon=ctx.createGain();newMon.channelCount=2;newMon.channelCountMode='explicit';newMon.channelInterpretation='speakers';newMon.gain.value=P.selfMonitor?P.selfMonitorVol:0;C.discordInputVolGain.connect(newMon);newMon.connect(ctx.destination);C.selfMonitorGain=newMon;b.selfMonitorGain=newMon;}if(C.micLevelAnalyser){try{if(b.n_mic_gain)b.n_mic_gain.disconnect(C.micLevelAnalyser);}catch(_){}}var newAn=ctx.createAnalyser();newAn.fftSize=512;C.discordInputVolGain.connect(newAn);C.micLevelAnalyser=newAn;if(C.startMeter)C.startMeter();try{var newRec=ctx.createMediaStreamDestination();newRec.channelCount=2;newRec.channelCountMode='explicit';newRec.channelInterpretation='speakers';C.discordInputVolGain.connect(newRec);C.micRecordStream=newRec.stream;b._recDest=newRec;}catch(_){}if(b.overDist)b.overDist.oversample='none';if(b.krystalWShaper)b.krystalWShaper.oversample='none';if(b.loudShaper)b.loudShaper.oversample='none';};var clamp=function(v,lo,hi){return Math.max(lo,Math.min(hi,v));};var applyStack=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx)return;if(!b._gainFixWired)rewireOut();var p=P,t0=ctx.currentTime;var setP=function(pr,v,tc){if(!pr||!Number.isFinite(v))return;try{if(pr.cancelScheduledValues)pr.cancelScheduledValues(t0);if(tc&&pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc);else pr.value=v;}catch(_){try{pr.value=v;}catch(__){}}};if(b.n_bass)setP(b.n_bass.frequency,p.preset1Active?188:80,0.015);var b1=p.eqBody,b2=p.eqMud,b3=p.eqPresence,b5=p.eqBite,b4=2;if(p.preset2Active&&!p.micYetiClassic){b1=2;b2=-3;b3=3.5;b5=2;}else if(p.micYetiClassic){b1=4;b2=-3;b3=3;b5=2;}if(p.useBlazin){b1-=1.9;b2-=3.7;b3+=2.2;b4=4.4;b5+=2.8;}if(p.useOverMode)b4=p.useBlazin?6.4:6;if(b.eq1)setP(b.eq1.gain,clamp(b1,-24,24),0.015);if(b.eq2)setP(b.eq2.gain,clamp(b2,-24,24),0.015);if(b.eq3)setP(b.eq3.gain,clamp(b3,-24,24),0.015);if(b.eq4)setP(b.eq4.gain,clamp(b4,-12,15),0.015);if(b.eq5)setP(b.eq5.gain,clamp(b5,-24,24),0.015);if(b.bassShelf)setP(b.bassShelf.gain,clamp((p.preset2Active&&!p.micYetiClassic)?2:p.bassGain,-18,18),0.015);if(b.trebleShelf)setP(b.trebleShelf.gain,clamp((p.preset2Active&&!p.micYetiClassic)?2:p.trebleGain,-18,18),0.015);if(b.preamp)setP(b.preamp.gain,p.preset2Active?Math.pow(10,2.5/20):1,0.015);var gDb=p.gain||0;var posDb=gDb>0?gDb:0;var driveLin=Math.pow(10,clamp(gDb,-40,100)/20);var blazG=p.useBlazin?Math.pow(10,clamp(15+gDb*0.5,-20,65)/20):1;if(b.blazinPreamp)setP(b.blazinPreamp.gain,blazG,0.015);if(p.useOverMode){if(b.overDist){b.overDist.oversample='none';if(b.overDist.curve!==null)b.overDist.curve=null;}if(b.overLimiter){b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.12;}if(b.n_gain)setP(b.n_gain.gain,Math.min(p.micDrive||60,80)*0.15*(gDb<0?driveLin:1),0.015);if(C.overMakeup)setP(C.overMakeup.gain,5,0.015);}else{if(b.overDist&&b.overDist.curve!==null)b.overDist.curve=null;if(b.overLimiter){b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;}if(b.n_gain)setP(b.n_gain.gain,driveLin,0.015);if(C.overMakeup)setP(C.overMakeup.gain,1,0.015);}if(C.hardClipperNode&&C.hardClipperNode.parameters){var pd=C.hardClipperNode.parameters.get('drive');if(pd)pd.value=1;}if(C.clipperMakeup)setP(C.clipperMakeup.gain,2.5,0.015);if(b.sweetPreampNode){if(p.useSweetChain){setP(b.sweetPreampNode.gain,Math.pow(10,37.4/20),0.015);setP(b.sweetLowShelf.gain,0.29,0.015);setP(b.sweetMidPeak.gain,0.08,0.015);setP(b.sweetHighShelf.gain,3.4,0.015);setP(b.sweetGainNode.gain,Math.pow(10,4.8/20),0.015);}else{setP(b.sweetPreampNode.gain,1,0.015);setP(b.sweetLowShelf.gain,0,0.015);setP(b.sweetMidPeak.gain,0,0.015);setP(b.sweetHighShelf.gain,0,0.015);setP(b.sweetGainNode.gain,1,0.015);}}if(C.krystalLow&&C.krystalMid&&C.krystalHigh){if(p.krystalEnabled){setP(C.krystalLow.gain,clamp(p.krystalDrive,-15,15),0.015);setP(C.krystalHigh.frequency,clamp(p.krystalTone,100,10000),0.015);setP(C.krystalHigh.gain,clamp((p.krystalMix||0)*15,0,15),0.015);setP(C.krystalMid.gain,0,0.015);}else{setP(C.krystalLow.gain,0,0.015);setP(C.krystalMid.gain,0,0.015);setP(C.krystalHigh.gain,0,0.015);}}if(C.krystalWShaper){C.krystalWShaper.oversample='none';var kd=Math.round(p.krystalWDrive||0);if(C._krD!==kd||C._krOn!==!!p.krystalEnabled){C.krystalWShaper.curve=p.krystalEnabled?C.makeKrystalCurve(kd):null;C._krD=kd;C._krOn=!!p.krystalEnabled;}if(C.krystalWTone)setP(C.krystalWTone.frequency,clamp(p.krystalWTone,100,10000),0.015);}if(C.krystalWMix&&C.krystalWDry){var kw=p.krystalEnabled?(p.krystalWMix||0):0;setP(C.krystalWMix.gain,kw,0.015);setP(C.krystalWDry.gain,p.krystalEnabled?Math.max(0.15,1-kw):1,0.015);}if(C.preStereoBoost)setP(C.preStereoBoost.gain,1,0.015);if(b.n_mic_gain)setP(b.n_mic_gain.gain,p.krystalEnabled?10:1,0.015);var baseM=4+posDb/6;if(p.useOverMode)baseM=8+posDb/3;if(p.useSweetChain)baseM=6+posDb/3;if(p.krystalEnabled)baseM*=8;if(gDb<0)baseM=Math.max(0.05,4*Math.pow(10,gDb/20));baseM=Math.min(baseM,2000);if(C.masterMakeup)setP(C.masterMakeup.gain,baseM,0.02);if(C.masterLimiter){C.masterLimiter.threshold.value=-1;C.masterLimiter.knee.value=0;C.masterLimiter.ratio.value=20;C.masterLimiter.attack.value=0.001;C.masterLimiter.release.value=0.05;}if(C.finalGain)setP(C.finalGain.gain,1.0,0.015);var lm=!!p.loudMax;var lmDriveEff=clamp((p.loudDrive||0)+(gDb<0?gDb*2.0:0),0,100);if(b.loudPre&&b.loudBypass&&b.loudOut){setP(b.loudBypass.gain,lm?0:1,0.01);setP(b.loudOut.gain,lm?1:0,0.01);setP(b.loudHP.frequency,clamp(p.loudHP||150,20,400),0.015);setP(b.loudPres.gain,clamp(p.loudPres||0,0,15),0.015);setP(b.loudPre.gain,Math.pow(10,lmDriveEff/20),0.012);if(b.loudShaper){if(b.loudShaper.curve!==null)b.loudShaper.curve=null;b.loudShaper.oversample='none';}}if(C._postAtten){var att=(lm&&gDb<-20)?Math.pow(10,(gDb+20)/20):1.0;setP(C._postAtten.gain,att,0.015);}var aoActive=!!(C.stereoMaxNode&&p.antiOvertalk);var totalDownDb=Math.max(0,posDb+(lm?lmDriveEff:0)+(aoActive?(p.aoDrive||18):0)+(p.useBlazin?15:0)+(p.useOverMode?10:0));if(C.micGateNode&&C.micGateNode.port){try{C.micGateNode.port.postMessage({amount:p.rrnoise||0,enabled:(p.rrnoise||0)>0.001,boostDb:totalDownDb});}catch(_){}}var mp3Lin=Math.min(580,(p.mp3Vol||1)*1.45*Math.pow(10,clamp(p.mp3DbBoost||0,0,48)/20));var doSwap=C._swapActive;if(C.mp3Nodes&&C.mp3Nodes.input)C.mp3Nodes.input.gain.value=(C.isMp3Playing&&!doSwap)?mp3Lin:0;if(C.mp3InputNode2)C.mp3InputNode2.gain.value=(doSwap&&C.isMp3Playing2)?mp3Lin:0;};var origBuild=C.build;C.build=function(stream){return origBuild.call(this,stream).then(function(outStream){try{rewireOut();applyStack();}catch(e){yexErr('gainBuild',e);}return outStream;});};var origUpd=C.update;C.update=function(){origUpd.call(this);try{applyStack();}catch(e){yexErr('gainUpd',e);}};var prevStop=window.__yexBgStop;window.__yexBgStop=function(){window.__yexGainInit=false;if(prevStop)try{prevStop();}catch(_){}};if(window.BienNodes){rewireOut();applyStack();}})();}catch(e){yexErr('gainEng',e);}try{(function __yexMasterFix(){if(window.__yexMasterInit)return;window.__yexMasterInit=true;if(P.realMonTx===undefined)P.realMonTx=true;var oc=document.getElementById('yex-perf-css');if(!oc){var ps=document.createElement('style');ps.id='yex-perf-css';ps.textContent=['\x23yex-root .yx-row,\x23yex-root .yx-chk-row,\x23yex-root .yx-btns button,\x23yex-root .ym-vst,\x23yex-root .ym-crow,\x23yex-root .yr-card,\x23yex-root .yr-erow{backdrop-filter:none!important;-webkit-backdrop-filter:none!important;contain:layout style;}','\x23yex-root .yx-scroll{-webkit-overflow-scrolling:touch;transform:translateZ(0);contain:layout style;}'].join('\n');document.head.appendChild(ps);}if(!window.__yexTxWSHooked&&window.WebSocket){window.__yexTxWSHooked=true;var prevSend=WebSocket.prototype.send;WebSocket.prototype.send=function(data){if(!window.__yex_killed&&typeof data==='string'&&data.charAt(0)==='{'){try{var u=this.url||'';if(u.indexOf('discord')!==-1){var j=JSON.parse(data);if(j&&j.op===4&&j.d&&j.d.self_mute!==undefined){window.__yexSelfMuted=!!j.d.self_mute;window.__yexInVoice=!!j.d.channel_id;if(!j.d.channel_id){window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;}if(window.__yexUpdMon)window.__yexUpdMon();}else if(j&&j.op===5&&j.d&&j.d.speaking!==undefined){if(!this.__yexCloseHooked){this.__yexCloseHooked=true;this.addEventListener('close',function(){if(window.__yexVoiceWS===this){window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;window.__yexInVoice=false;if(window.__yexUpdMon)window.__yexUpdMon();}});}window.__yexVoiceWS=this;window.__yexInVoice=true;window.__yexSeenOp5=true;window.__yexDiscordSpeaking=!!(j.d.speaking&3);if(window.__yexUpdMon)window.__yexUpdMon();}}}catch(_){}}return prevSend.call(this,data);};}var smEl=document.getElementById('selfMonitor');if(smEl&&!document.getElementById('realMonTx')){var smRow=smEl.closest?smEl.closest('.yx-chk-row'):smEl.parentNode;if(smRow&&smRow.parentNode){var r1=document.createElement('div');r1.className='yx-chk-row';r1.innerHTML='<input type="checkbox" id="realMonTx"'+(P.realMonTx?' checked':'')+'><label for="realMonTx">Solo al estar en Verde (TX 100\x25 Real)</label>';var r2=document.createElement('div');r2.id='yex-tx-st';r2.style.cssText='font-size:10px;font-weight:700;padding:5px 10px;margin:-1px 0 6px 0;border-radius:9px;background:rgba(0,0,0,0.32);border:1px solid rgba(255,255,255,0.10);color:rgb(148,163,184);text-align:center;letter-spacing:0.3px;';r2.textContent='PRUEBA LOCAL';smRow.parentNode.insertBefore(r1,smRow.nextSibling);smRow.parentNode.insertBefore(r2,r1.nextSibling);var cb=document.getElementById('realMonTx');if(cb)cb.onchange=function(){P.realMonTx=cb.checked;updateRealMon();if(C&&C._syncSelfMonitor)C._syncSelfMonitor();if(C&&C.scheduleSave)C.scheduleSave();};var cbOp=document.getElementById('opusRealMon');if(cbOp)cbOp.onchange=function(){P.opusRealMon=cbOp.checked;if(!cbOp.checked&&C){C._opusLoopbackLive=false;C._opusLoopNextTime=0;}updateRealMon();if(C&&C._syncSelfMonitor)C._syncSelfMonitor();if(C&&C.scheduleSave)C.scheduleSave();};var cbHr=document.getElementById('opusHeadroom18');if(cbHr)cbHr.onchange=function(){P.opusHeadroom18=cbHr.checked;if(C&&C._syncSelfMonitor)C._syncSelfMonitor();if(C&&C.scheduleSave)C.scheduleSave();};}}var lastHeal=0;var healSenders=function(force){var now=performance.now();if(!force&&now-lastHeal<3500)return;lastHeal=now;if((Date.now()-(window.__yexVcSwitchAt||0))<1200)return;var curTr=window.BienNodes&&window.BienNodes.dest&&window.BienNodes.dest.stream.getAudioTracks()[0];if(!curTr||curTr.readyState!=='live'||typeof NET==='undefined'||!NET.pcs)return;var fnRT=window.__yexOrigRT||(window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack);if(!fnRT)return;var pc=window.__yexLatestPC;if(!pc||pc.connectionState!=='connected'||pc.signalingState==='closed')return;try{var sns=pc.getSenders();for(var j=0;j<sns.length;j++){var sn=sns[j],tr=sn&&sn.track;if(tr&&tr.kind==='audio'&&(tr!==curTr||tr.readyState!=='live')){try{fnRT.call(sn,curTr).catch(function(){});}catch(_){}}}}catch(_){}};var getTxState=function(){var pcs=(typeof NET!=='undefined'&&NET.pcs)?NET.pcs:[];var liveN=0,senderLive=false;for(var i=0;i<pcs.length;i++){var pc=pcs[i];try{if(!pc||pc.connectionState==='closed'||pc.signalingState==='closed')continue;liveN++;var sns=pc.getSenders();for(var j=0;j<sns.length;j++){var tr=sns[j]&&sns[j].track;if(tr&&tr.kind==='audio'&&tr.readyState==='live')senderLive=true;}}catch(_){}}var vOpen=!!(window.__yexVoiceWS&&window.__yexVoiceWS.readyState===1);var inCall=vOpen||!!window.__yexInVoice||liveN>0;if(!inCall)return{code:'LOCAL',allow:true,lbl:'PRUEBA LOCAL (Fuera de voz)',col:'\x2394a3b8'};if(window.__yexSelfMuted||(P.micMuted&&!C._swapActive))return{code:'MUTE',allow:false,lbl:'MUTEADO (Nadie te escucha)',col:'\x23f43f5e'};if(liveN>0&&!senderLive){healSenders(false);return{code:'SIN TX',allow:false,lbl:'RECONECTANDO PISTA...',col:'\x23f43f5e'};}if(window.__yexSeenOp5&&!window.__yexDiscordSpeaking)return{code:'NO TX',allow:false,lbl:'NO EN VERDE (Discord no transmite)',col:'\x23f59e0b'};if(window.__yexSeenOp5&&window.__yexDiscordSpeaking)return{code:'TX',allow:true,lbl:'EN VERDE \u2022 TX 100\x25 REAL'+(NET.status==='bad'?' (MONO)':' (STEREO)'),col:'\x2322c55e'};return{code:'VOZ',allow:true,lbl:'EN LLAMADA'+(NET.status==='bad'?' (MONO)':' (STEREO)'),col:'\x2322c55e'};};var lastTxLbl='',lastTxCol='',lastMonTgt=-1;var updateRealMon=function(){var tx=getTxState();window.__yexLastTx=tx;var stEl=document.getElementById('yex-tx-st');if(stEl){if(tx.lbl!==lastTxLbl){stEl.textContent=tx.lbl;lastTxLbl=tx.lbl;}if(tx.col!==lastTxCol){stEl.style.color=tx.col;stEl.style.borderColor=tx.col+'55';lastTxCol=tx.col;}}var ctx=C&&C.engineCtx;if(!ctx)return;var t0=ctx.currentTime;if(C._monMtx&&C._monMtx._isM){C._monMtx._isM=false;C._monMtx.gLL.gain.value=1;C._monMtx.gLR.gain.value=0;C._monMtx.gRL.gain.value=0;C._monMtx.gRR.gain.value=1;}if(C._masterSelfMon&&typeof C._syncSelfMonitor==="function"){C._syncSelfMonitor();}else if(C.selfMonitorGain){var opusLoopOn=Boolean(C._opusLoopbackLive&&P.opusRealMon!==false&&(Date.now()-(C._opusLoopbackLastAt||0))<380);var allow=P.selfMonitor&&(P.realMonTx===false||tx.allow)&&!opusLoopOn;var tgt=allow?(P.selfMonitorVol||1):0;if(lastMonTgt!==tgt){lastMonTgt=tgt;try{C.selfMonitorGain.gain.cancelScheduledValues(t0);C.selfMonitorGain.gain.setTargetAtTime(tgt,t0,tgt>0?0.006:0.012);}catch(_){C.selfMonitorGain.gain.value=tgt;}}}};window.__yexUpdMon=updateRealMon;var rvbTimer=null;var syncReverbAndGraph=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx)return;var t0=ctx.currentTime;if(b.overDist)b.overDist.oversample='none';if(C.krystalWShaper)C.krystalWShaper.oversample='none';if(b.loudShaper)b.loudShaper.oversample='none';if(C&&C._applyFastReverb){if(C._fullReverb)C._applyFastReverb(C._fullReverb,ctx,P);if(C._fastReverb)C._applyFastReverb(C._fastReverb,ctx,P);}var need3D=!!(P.micPosY!==0||P.micPosZ!==0||P.micAutoPan);if(C.preStereoBoost&&b.mic3DInput&&b.micPanner&&b.micInHeadPanner){if(!need3D&&b._g3d!==false){try{C.preStereoBoost.disconnect(b.mic3DInput);}catch(_){}try{b.micPanner.disconnect(b.micInHeadPanner);}catch(_){}if(b.spRefM)try{b.spRefM.disconnect(b.micInHeadPanner);}catch(_){}b._g3d=false;}else if(need3D&&b._g3d===false){try{C.preStereoBoost.connect(b.mic3DInput);}catch(_){}try{b.micPanner.connect(b.micInHeadPanner);}catch(_){}if(b.spRefM)try{b.spRefM.connect(b.micInHeadPanner);}catch(_){}b._g3d=true;}}var needOver=!!P.useOverMode;if(C.overMakeup&&b.overLimiter&&b.micAntiAlias){if(!needOver&&b._gOver!==false){try{C.overMakeup.disconnect(b.overLimiter);}catch(_){}try{b.overLimiter.disconnect(b.micAntiAlias);}catch(_){}try{C.overMakeup.connect(b.micAntiAlias);}catch(_){}b._gOver=false;}else if(needOver&&b._gOver===false){try{C.overMakeup.disconnect(b.micAntiAlias);}catch(_){}try{C.overMakeup.connect(b.overLimiter);}catch(_){}try{b.overLimiter.connect(b.micAntiAlias);}catch(_){}b._gOver=true;}}};var wrapPort=function(node){if(!node||!node.port||node.port.__yxDedup)return;var origPM=node.port.postMessage.bind(node.port),lastKey='';node.port.__yxDedup=true;node.port.postMessage=function(msg){try{var k=JSON.stringify(msg);if(k===lastKey)return;lastKey=k;}catch(_){}return origPM(msg);};};var ensureStereoTap=function(){var bn=window.BienNodes,ctx=C&&C.engineCtx;if(!bn||!ctx)return null;var tap=bn._finalTap||bn._force2chNode||C.finalGain;if(!tap)return null;var rg=window.__yexSelfRig;if(rg&&rg.tap===tap&&rg.ctx===ctx)return rg;if(rg){try{rg.tap.disconnect(rg.bus);}catch(_){}try{rg.bus.disconnect();rg.split.disconnect();}catch(_){}}try{var bus=ctx.createGain();bus.channelCount=2;bus.channelCountMode='explicit';bus.channelInterpretation='speakers';var split=ctx.createChannelSplitter(2),anL=ctx.createAnalyser(),anR=ctx.createAnalyser();anL.fftSize=1024;anR.fftSize=1024;anL.smoothingTimeConstant=0.35;anR.smoothingTimeConstant=0.35;tap.connect(bus);bus.connect(split);split.connect(anL,0);split.connect(anR,1);rg={ctx:ctx,tap:tap,bus:bus,split:split,anL:anL,anR:anR};window.__yexSelfRig=rg;return rg;}catch(_){return null;}};var wireMaster=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus)return;wrapPort(C.micPitchNode);wrapPort(C.autoTuneNode);wrapPort(C.micGateNode);wrapPort(C.stereoMaxNode);if(C.micGateNode&&C.micGateNode.setAmount)C.micGateNode.setAmount(P.rrnoise||0);if(!b._masterWired){b._masterWired=true;var tap=b._finalTap||b._force2chNode||C.finalGain;if(tap){if(!C._masterSelfMon){if(C.micLevelAnalyser){try{tap.disconnect(C.micLevelAnalyser);}catch(_){}try{C.micLevelAnalyser.disconnect();}catch(_){}}if(C.selfMonitorGain){try{C.selfMonitorGain.gain.value=0;C.selfMonitorGain.disconnect();}catch(_){}}var sp=ctx.createChannelSplitter(2),mg=ctx.createChannelMerger(2);var gLL=ctx.createGain(),gLR=ctx.createGain(),gRL=ctx.createGain(),gRR=ctx.createGain();gLL.gain.value=1;gLR.gain.value=0;gRL.gain.value=0;gRR.gain.value=1;var monG=ctx.createGain();monG.gain.value=0;tap.connect(sp);sp.connect(gLL,0);sp.connect(gLR,0);sp.connect(gRL,1);sp.connect(gRR,1);gLL.connect(mg,0,0);gLR.connect(mg,0,1);gRL.connect(mg,0,0);gRR.connect(mg,0,1);mg.connect(monG);monG.connect(ctx.destination);C.selfMonitorGain=monG;b.selfMonitorGain=monG;C._monMtx={gLL:gLL,gLR:gLR,gRL:gRL,gRR:gRR,_isM:false};}else{C.selfMonitorGain=C._masterSelfMon;b.selfMonitorGain=C._masterSelfMon;}lastMonTgt=-1;ensureStereoTap();}}syncReverbAndGraph();if(!window.__landerHookEngineOnly)healSenders(false);updateRealMon();};C.startMeter=function(){if(this.micLevelMeterInterval)clearInterval(this.micLevelMeterInterval);var self=this,meter=document.getElementById('micLevelMeter'),led=document.getElementById('yex-stereoLed'),root=document.getElementById('yex-root'),pDb=document.getElementById('ym-pdb'),pDot=document.getElementById('ym-pdot');if(!meter)return;var bL=new Float32Array(1024),bR=new Float32Array(1024),smRms=-96,pkHold=-96,pkT=0,tick=0,lastTxt='',lastCol='',lastPct=-9,lastPkP=-9,lastLed='',lastNetKey='',wasMin=false;this.micLevelMeterInterval=setInterval(function(){if(window.__yex_killed){clearInterval(self.micLevelMeterInterval);return;}if(document.hidden&&!(P.micReverb&&P.micReverbCounter))return;var rg=ensureStereoTap();if(!rg||!rg.anL||!rg.anR)return;rg.anL.getFloatTimeDomainData(bL);rg.anR.getFloatTimeDomainData(bR);var sL=0,sR=0,pk=0;for(var i=0;i<1024;i+=4){var l=bL[i],r=bR[i];sL+=l*l;sR+=r*r;var al=l<0?-l:l,ar=r<0?-r:r;if(al>pk)pk=al;if(ar>pk)pk=ar;}var rms=Math.sqrt(0.5*(sL+sR)/256),rmsDb=rms>1e-5?20*Math.log10(rms):-96,pkDb=pk>1e-5?20*Math.log10(pk):-96;if(rmsDb>-65)smRms=smRms<-75?rmsDb:(smRms+(rmsDb-smRms)*(rmsDb>smRms?0.62:0.24));else smRms=Math.max(-96,smRms-5);var now=performance.now();if(pkDb>=pkHold){pkHold=pkDb;pkT=now;}else if(now-pkT>1100){pkHold=Math.max(pkDb,pkHold-2.8);}var bb=window.BienNodes;if(bb&&bb.micWet&&P.micReverb&&P.micReverbCounter){bb.micWet.gain.value=smRms<P.micReverbCounterThreshold?0:(P.micReverbVol||0.6)*0.8;}tick++;if((tick&3)===1)updateRealMon();var tx=window.__yexLastTx||{code:'LOCAL',allow:true,col:'\x2394a3b8'};var isMin=!!(root&&root.classList.contains('ym-min'));if(isMin!==wasMin){wasMin=isMin;lastTxt='';lastPct=-9;}if(isMin){if(pDb){var pTxt=smRms<=-62?'-inf':smRms.toFixed(1);if(pTxt!==lastTxt){pDb.textContent=pTxt;lastTxt=pTxt;}}if(pDot){var dc=tx.code==='TX'?'\x2322c55e':(tx.code==='NO TX'&&smRms>-45?'\x23f59e0b':(tx.code==='MUTE'?'\x23f43f5e':(led&&led.style.background?led.style.background:'\x23e9b32b')));if(dc!==lastLed){pDot.style.background=dc;lastLed=dc;}}}else{var rTxt=smRms<=-62?'-inf':smRms.toFixed(1),kTxt=pkHold<=-62?'-inf':pkHold.toFixed(1);var txt=tx.code+'  '+rTxt+' dB  PK '+kTxt;var col='\x2394a3b8';if(tx.code==='MUTE'||tx.code==='SIN TX')col='\x23f43f5e';else if(tx.code==='NO TX'&&smRms>-45)col='\x23f59e0b';else if(pkHold>-0.8)col='\x23ef4444';else if(smRms>-14)col='\x23f59e0b';else if(smRms>-44)col='\x2322c55e';var pct=smRms<=-62?0:Math.max(0,Math.min(100,Math.round((smRms+60)/60*100)));var pkP=pkHold<=-62?0:Math.max(pct,Math.min(99,Math.round((pkHold+60)/60*100)));if(txt!==lastTxt){meter.textContent=txt;lastTxt=txt;}if(col!==lastCol){meter.style.color=col;meter.style.borderColor=col+'66';lastCol=col;}if(Math.abs(pct-lastPct)>=2||Math.abs(pkP-lastPkP)>=2){meter.style.background=pkP>pct+1?('linear-gradient(to right,'+col+'50 0\x25,'+col+'24 '+pct+'\x25,rgba(255,255,255,0.05) '+pct+'\x25,rgba(255,255,255,0.05) '+(pkP-1)+'\x25,'+col+'cc '+pkP+'\x25,rgba(255,255,255,0.05) '+(pkP+1)+'\x25,rgba(255,255,255,0.05) 100\x25)'):('linear-gradient(to right,'+col+'50 0\x25,'+col+'24 '+pct+'\x25,rgba(255,255,255,0.05) '+pct+'\x25,rgba(255,255,255,0.05) 100\x25)');lastPct=pct;lastPkP=pkP;}}if(tick>=24){tick=0;if(led){try{var nKey=NET.pcs.length+'|'+NET.patchedLocal+'|'+NET.patchedRemote;if(nKey!==lastNetKey||NET.status==='none'){refreshNetStatus();lastNetKey=nKey;}}catch(_){}var run=self.engineCtx&&self.engineCtx.state==='running';var bg=!run?'\x23e9b32b':(NET.status==='ok'?'\x232eb872':(NET.status==='bad'?'\x23dc143c':'\x23e9b32b'));if(led.style.background!==bg)led.style.background=bg;}}},120);};var onVis=function(){var v=document.getElementById('ym-bg-vid');if(!v||!v.src)return;if(document.hidden){try{v.pause();}catch(_){}}else{try{var cfg=JSON.parse(localStorage.getItem('yex_min_cfg_v5')||'{}');if(cfg.bgMode==='media'&&!cfg.bgPause)v.play().catch(function(){});}catch(_){}}};document.addEventListener('visibilitychange',onVis);var _oBld=C.build;C.build=function(stream){return _oBld.apply(this,arguments).then(function(st2){try{wireMaster();C.startMeter();}catch(e){yexErr('mBld',e);}return st2;});};var _oUpd=C.update;C.update=function(){_oUpd.call(this);try{syncReverbAndGraph();updateRealMon();}catch(_){}};var prevStop=window.__yexBgStop;window.__yexBgStop=function(){document.removeEventListener('visibilitychange',onVis);if(rvbTimer){clearTimeout(rvbTimer);rvbTimer=null;}var pc=document.getElementById('yex-perf-css');if(pc)pc.remove();window.__yexMasterInit=false;window.__yexTxWSHooked=false;window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;window.__yexSelfMuted=false;window.__yexInVoice=false;if(prevStop)try{prevStop();}catch(_){}};if(window.BienNodes){wireMaster();C.startMeter();}})();}catch(e){yexErr('masterFix',e);}
},
row:function(id,val,min,max,curr,lbl,step){step=step||'0.1';return '<div class="yx-row"><div class="yx-box"></div><div class="yx-val" id="v-'+id+'">'+val+'</div><input type="range" id="'+id+'" min="'+min+'" max="'+max+'" step="'+step+'" value="'+curr+'"><div class="yx-lbl">'+lbl+'</div></div>';},
chk:function(id,lbl,checked){return '<div class="yx-chk-row"><input type="checkbox" id="'+id+'"'+(checked?' checked':'')+'><label for="'+id+'">'+lbl+'</label></div>';},
sel:function(id,lbl,opts,curr){var h='<div class="yx-row" style="margin-bottom:8px;"><div class="yx-box"></div><div class="yx-lbl" style="width:80px;font-size:10px;">'+lbl+'</div><select id="'+id+'" class="yx-sel">';opts.forEach(function(o){h+='<option value="'+o+'"'+(o===curr?' selected':'')+'>'+o+'</option>';});h+='</select></div>';return h;},
logic:function(){
var presetEl=document.getElementById('micPreset');
if(presetEl){
presetEl.addEventListener('change',function(e){
var p=e.target.value;
var setP=function(id,val){P[id]=val;var el=document.getElementById(id);if(!el)return;if(el.type==='checkbox'){el.checked=!!val;return;}el.value=val;var vel=document.getElementById('v-'+id);if(vel)vel.innerText=Number(val).toFixed(3);try{el.style.setProperty('--value',((val-el.min)/(el.max-el.min)*100)+'%');}catch(_){}};
var clearAll=function(){setP('micPosX',0);setP('micPosY',0);setP('micPosZ',0);setP('micQuickHaas',0);setP('micWider',0);setP('micInHeadPan',0);setP('micHaas',0);setP('micAutoPan',false);setP('micAutoDodge',false);setP('micPanToOpponent',false);};
clearAll();
var XS={'Left Very Soft':-2,'Right Very Soft':2,'Left Soft':-4,'Right Soft':4,'Left Medium':-6,'Right Medium':6,'Left Strong':-8,'Right Strong':8,'Left Extreme':-10,'Right Extreme':10,'Far Left':-10,'Far Right':10};
if(XS.hasOwnProperty(p))setP('micPosX',XS[p]);
else if(p==='Up')setP('micPosY',8);
else if(p==='Down')setP('micPosY',-8);
else if(p==='Front')setP('micPosZ',8);
else if(p==='Back')setP('micPosZ',-8);
else if(p==='In-Head Left')setP('micInHeadPan',-0.8);
else if(p==='In-Head Right')setP('micInHeadPan',0.8);
else if(p==='FULL Left'){setP('micPosX',-10);setP('micInHeadPan',-1);}
else if(p==='FULL Right'){setP('micPosX',10);setP('micInHeadPan',1);}
else if(p==='Wide Left'){setP('micPosX',-6);setP('micInHeadPan',-0.4);}
else if(p==='Wide Right'){setP('micPosX',6);setP('micInHeadPan',0.4);}
else if(p==='Auto Slow'){setP('micAutoPan',true);setP('micXMod',3);setP('micXModSpeed',0.5);}
else if(p==='Auto Fast'){setP('micAutoPan',true);setP('micXMod',6);setP('micXModSpeed',3);}
else if(p==='Auto Wild'){setP('micAutoPan',true);setP('micXMod',10);setP('micXModSpeed',6);}
else if(p==='Follow Opponent')setP('micPanToOpponent',true);
else if(p==='Dodge Opponent')setP('micAutoDodge',true);
P.micPreset=p;C.update();C.scheduleSave();
});
}
var sliderIds=['gain','bitrate','mp3Vol','mp3DbBoost','micPosX','micPosY','micPosZ','micXMod','micXModSpeed','micYMod','micYModSpeed','micPitch','pitchSmooth','autotune','autotuneSpeed','clipHardness','clipKnee','micDrive','micReverbVol','micReverbDecay','micInHeadPan','micAutoInHeadSpeed','micReverbCounterThreshold','rrnoise','opusComplexity','eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain','selfMonitorVol','loudDrive','loudPres','loudHP','krystalDrive','krystalTone','krystalMix','krystalWDrive','krystalWTone','krystalWMix'];
sliderIds.forEach(function(k){
var el=document.getElementById(k);
if(!el)return;
var upd=function(){
var v=parseFloat(el.value);
if(k==='bitrate'){v=Math.round(v);el.value=v;P[k]=v;var ve=document.getElementById('v-'+k);if(ve)ve.innerText=v;}
else if(k==='gain'){P[k]=v;var ve2=document.getElementById('v-'+k);if(ve2)ve2.innerText=v.toFixed(1)+' dB';}
else if(k==='clipHardness'){v=Math.round(v);el.value=v;P[k]=v;var ve3=document.getElementById('v-'+k);if(ve3)ve3.innerText=v;C._curves=null;C.initCurves();}
else if(k==='krystalDrive'){v=Math.round(v);el.value=v;P[k]=v;var vd=document.getElementById('v-'+k);if(vd)vd.innerText=v+' dB';}
else if(k==='krystalTone'||k==='krystalWDrive'||k==='krystalWTone'){v=Math.round(v);el.value=v;P[k]=v;var ve4=document.getElementById('v-'+k);if(ve4)ve4.innerText=v;}
else{P[k]=v;var ve5=document.getElementById('v-'+k);if(ve5)ve5.innerText=v.toFixed(3);}
clearTimeout(el._t);el._t=setTimeout(function(){C.update();},48);
el.style.setProperty('--value',((v-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'%');
C.scheduleSave();
};
el.addEventListener('input',upd);el.addEventListener('change',upd);
});
document.querySelectorAll('#yex-root input[type=checkbox]').forEach(function(c){c.addEventListener('change',function(e){P[c.id]=e.target.checked;C.update();C.scheduleSave();});});
document.querySelectorAll('#yex-root select').forEach(function(s){if(s.id==='micPreset')return;s.addEventListener('change',function(e){P[s.id]=e.target.value;C.update();C.scheduleSave();});});
document.getElementById('mp3Loader').onchange=function(e){var file=e.target.files[0];if(!file)return;document.getElementById('mp3Name').innerText=file.name;C.loadMp3(file);e.target.value='';};
var unlockA=function(){[C._mp3Audio,C._mp3Audio2].forEach(function(a){if(a&&a.src&&!a._unlocked){var sv=a.volume;a.volume=0;try{var pr=a.play();if(pr&&pr.then){pr.then(function(){a.pause();a.currentTime=0;a.volume=sv;a._unlocked=true;}).catch(function(){a.volume=sv;});}else{a._unlocked=true;a.volume=sv;}}catch(err){a.volume=sv;}}});};
document.getElementById('btnPlayMp3').onclick=function(){unlockA();C.playMp3();};
document.getElementById('btnStopMp3').onclick=function(){C.stopMp3();};
document.getElementById('btnRefreshMp3').onclick=function(){if(C.isMp3Playing){C.stopMp3();setTimeout(function(){C.playMp3();},150);}};
document.getElementById('mp3Loader2').onchange=function(e){var file=e.target.files[0];if(!file)return;document.getElementById('mp3Name2').innerText=file.name;C.loadMp32(file);e.target.value='';};
document.getElementById('btnPlayMp32').onclick=function(){unlockA();if(C.engineCtx&&C.engineCtx.state!=='running')C.engineCtx.resume().catch(function(){});C.playMp32();};
document.getElementById('btnStopMp32').onclick=function(){C.stopMp32();};
document.getElementById('btnRecordMic').onclick=function(){if(C.isRecording)C.stopMicRecording();else C.startMicRecording();};
document.getElementById('btnPreset1').onclick=function(){C.togglePreset1();};
document.getElementById('btnPreset2').onclick=function(){C.togglePreset2();};
document.getElementById('btnResetAll').onclick=function(){
  var ok=true;try{ok=confirm('¿Resetear TODOS los parámetros del Hook y Paneos?');}catch(_){ok=true;}
  if(ok){
    P._panPresetId='off';P._panRackJson='';
    C.resetParams();
    if(window.__landerRefreshPanUI)window.__landerRefreshPanUI();
  }
};
document.getElementById('btnForceStereo').onclick=function(){C.applyIOSFix();try{if(C.engineCtx&&C.engineCtx.state!=='running')C.engineCtx.resume();}catch(e){}var st='';try{refreshNetStatus();st='Red: '+NET.status+'\n'+NET.detail+'\nSDP parcheado: local '+NET.patchedLocal+' / remoto '+NET.patchedRemote;if(NET.status==='bad'||NET.status==='none')st+='\n\nSi sigue en mono: sal del canal de voz y vuelve a entrar.';if(NET.lastErr)st+='\nError SDP: '+NET.lastErr;}catch(e){st=String(e);}alert('Fix estéreo reaplicado.\n\n'+st);};
document.getElementById('btnDebug').onclick=function(){var ex=document.getElementById('yex-debug-overlay');if(ex){ex.remove();return;}var d=document.createElement('pre');d.id='yex-debug-overlay';d.style.cssText='position:fixed;top:40px;left:40px;max-width:90vw;max-height:70vh;overflow:auto;background:rgba(0,0,0,0.9);color:#0f0;font:11px monospace;padding:12px;border-radius:6px;z-index:2147483647;white-space:pre-wrap;';document.body.appendChild(d);var upd=function(){var e=document.getElementById('yex-debug-overlay');if(!e)return;e.textContent='YEX DEBUG\n'+JSON.stringify(C.diagnostics(),null,2);e._t=setTimeout(upd,500);};upd();};
document.getElementById('btnKillSwitch').onclick=function(){if(!confirm('Restaurar audio original?'))return;try{if(C._muteInterval)clearInterval(C._muteInterval);if(C._mutePending)clearTimeout(C._mutePending);if(C._autoReapplyInterval)clearInterval(C._autoReapplyInterval);if(C._iosPannerInterval)clearInterval(C._iosPannerInterval);if(C._visibilityHandler)document.removeEventListener('visibilitychange',C._visibilityHandler);if(C._pageShowHandler)window.removeEventListener('pageshow',C._pageShowHandler);if(window.BienNodes&&window.BienNodes.dest){try{window.BienNodes.dest.stream.getAudioTracks().forEach(function(t){t.stop();});}catch(e){}}if(window.__yex_nativeGUM&&navigator.mediaDevices)navigator.mediaDevices.getUserMedia=window.__yex_nativeGUM;window.__yex_killed=true;if(C.engineCtx){try{C.engineCtx.close();}catch(e){}C.engineCtx=null;}C.processedStream=null;C.cleanupOldNodes();alert('Audio original restaurado.');if(window.__yexBgStop)window.__yexBgStop();if(window.__yexForceAlive){clearInterval(window.__yexForceAlive);window.__yexForceAlive=null;}if(C.micLevelMeterInterval)clearInterval(C.micLevelMeterInterval);if(C._fadeInterval)clearInterval(C._fadeInterval);if(C._saveTimer)clearTimeout(C._saveTimer);if(window.opponentAnalyzerTimer)clearTimeout(window.opponentAnalyzerTimer);if(window.__yexOrigWSSend&&window.WebSocket)WebSocket.prototype.send=window.__yexOrigWSSend;if(window.__yexOrigPC){window.RTCPeerConnection=window.__yexOrigPC;if(window.webkitRTCPeerConnection)window.webkitRTCPeerConnection=window.__yexOrigPC;}if(window.__yexOrigRT&&window.RTCRtpSender)window.RTCRtpSender.prototype.replaceTrack=window.__yexOrigRT;if(window.__yexOrigMedia){var om=window.__yexOrigMedia;try{if(om.volume)Object.defineProperty(HTMLMediaElement.prototype,'volume',om.volume);}catch(_){}try{if(om.pause)HTMLMediaElement.prototype.pause=om.pause;}catch(_){}try{if(om.enabled)Object.defineProperty(MediaStreamTrack.prototype,'enabled',om.enabled);}catch(_){}}try{if(C._mp3Audio){C._mp3Audio.pause();C._mp3Audio.remove();}if(C._mp3Audio2){C._mp3Audio2.pause();C._mp3Audio2.remove();}}catch(_){}try{if(window.DiscordIncomingCtx){window.DiscordIncomingCtx.close();window.DiscordIncomingCtx=null;}}catch(_){}window.__fakeDeafActive=false;window.__yexPrioActive=false;window.__yexMinInit=false;['yex-root','yex-debug-overlay','pv-wider','quickhaas','pnp','polarity','fpx-bar','yex-prio-btn','yex-deaf-btn','yex-dummy-incoming','yex-main-css','yex-float-css','yex-min-css'].forEach(function(id){var r=document.getElementById(id);if(r)r.remove();});}catch(e){alert('Error: '+((e&&e.message)||e));}};
var root=document.getElementById('yex-root');var m=false;
root.querySelector('.yx-close').onclick=function(){m=!m;root.querySelector('.yx-scroll').style.display=m?'none':'block';root.style.height=m?'auto':'520px';};
var fsBtn=document.getElementById('btnFullscreen');
if(fsBtn)fsBtn.onclick=function(){if(!document.fullscreenElement){if(document.documentElement.requestFullscreen)document.documentElement.requestFullscreen();}else if(document.exitFullscreen)document.exitFullscreen();};
root.addEventListener('mousedown',function(){if(C.engineCtx&&C.engineCtx.state!=='running')C.engineCtx.resume().catch(function(){});});
},
style:function(){
var s=document.createElement('style');
s.textContent=[
'#yex-root{position:fixed;top:20px;left:20px;width:345px;height:520px;background:linear-gradient(rgba(255,243,245,0.88),rgba(255,255,255,0.94));border:2px solid #ffb6c1;font-family:"Roboto Mono",monospace;color:#4a0f30;z-index:9999999;font-size:11px;display:flex;flex-direction:column;border-radius:6px;overflow:hidden}',
'.yx-head{padding:6px 10px;background:rgba(255,192,203,0.6);display:flex;justify-content:space-between;align-items:center;cursor:move;border-bottom:1px solid #ffb6c1}',
'.yx-title{display:flex;align-items:center;width:100%;color:#4a0f30;font-weight:bold;font-size:11px}',
'.yx-bar{width:8px;height:8px;background:#ff69b4;margin-right:6px;border-radius:50%}',
'.yx-line{flex:1;height:1px;background:#ffc0cb;margin-left:10px;margin-right:10px}',
'.yx-close{background:#ff4d6d;border:none;color:white;width:18px;height:18px;font-size:12px;cursor:pointer;border-radius:4px}',
'.yx-scroll{padding:10px;overflow-y:auto;flex:1}',
'.yx-row{display:flex;align-items:center;margin-bottom:5px}',
'.yx-box{width:8px;height:8px;background:#ff69b4;margin-right:6px;border-radius:2px;flex-shrink:0}',
'.yx-val{width:55px;background:#fff;text-align:center;margin-right:5px;color:#ff1493;padding:2px 0;border:1px solid #ffc0cb;font-weight:bold;border-radius:3px;flex-shrink:0;font-size:10px}',
'.yx-val-long{width:95px;background:#fff;text-align:center;margin-right:5px;color:#ff1493;padding:2px 0;border:1px solid #ffc0cb;font-weight:bold;border-radius:3px;font-size:10px}',
'#yex-root input[type=range]{flex:1;-webkit-appearance:none;height:12px;background:#fff;margin-right:5px;border:1px solid #ffc0cb;border-radius:6px;overflow:hidden;touch-action:none;min-width:0}',
'#yex-root input[type=range]::-webkit-slider-thumb{-webkit-appearance:none;width:0;height:0}',
'#yex-root input[type=range]::-webkit-slider-runnable-track{background:linear-gradient(to right,#ff69b4 0%,#ff69b4 var(--value,0%),#fff var(--value,0%),#fff 100%)}',
'.yx-lbl{width:80px;text-align:left;color:#701c4b;overflow:hidden;white-space:nowrap;font-weight:bold;font-size:10px;flex-shrink:0}',
'.yx-sel{flex:1;background:#fff;border:1px solid #ffc0cb;color:#ff1493;font-weight:bold;border-radius:4px;padding:2px;font-family:inherit;font-size:10px;min-width:0}',
'.yx-chk-row{display:flex;align-items:center;margin-bottom:4px}',
'.yx-chk-row input{accent-color:#ff69b4;margin-right:8px;width:13px;height:13px;cursor:pointer}',
'.yx-chk-row label{color:#4a0f30;font-weight:bold;cursor:pointer;font-size:10px}',
'.yx-sec{display:flex;align-items:center;margin-top:12px;margin-bottom:6px;color:#ff1493;font-weight:bold;text-transform:uppercase;font-size:10px}',
'.yx-sec-bar{width:4px;height:10px;background:#ff69b4;margin-right:6px}',
'.yx-sec-line{flex:1;height:1px;background:#ffc0cb;margin-left:10px}',
'#mp3Loader{width:100%;color:#ff1493;font-size:10px;background:#fff;border:1px solid #ffc0cb;padding:3px;border-radius:4px;font-family:inherit;font-weight:bold}',
'.yx-btns{display:flex;flex-direction:column;gap:3px;margin-bottom:5px}',
'.yx-btns button{background:#fff;border:1px solid #ffb6c1;color:#701c4b;text-align:center;padding:5px 8px;font-family:inherit;font-size:10px;cursor:pointer;border-radius:4px;font-weight:bold}',
'.yx-btns button:hover{background:#fff0f5;border-color:#ff69b4;color:#ff1493}',
'::-webkit-scrollbar{width:6px}::-webkit-scrollbar-track{background:rgba(255,255,255,0.4)}::-webkit-scrollbar-thumb{background:#ffc0cb;border-radius:3px}'
].join('\n');
document.head.appendChild(s);
document.querySelectorAll('#yex-root input[type=range]').forEach(function(i){var u=function(){i.style.setProperty('--value',((i.value-i.min)/(i.max-i.min)*100)+'%');};i.addEventListener('input',u);u();});
},
drag:function(el){
var h=el.querySelector('.yx-head');var d=false,x,y;
var start=function(e){d=true;var ev=e.touches?e.touches[0]:e;x=el.offsetLeft-ev.clientX;y=el.offsetTop-ev.clientY;};
var end=function(){d=false;};
var move=function(e){if(d){var ev=e.touches?e.touches[0]:e;el.style.left=ev.clientX+x+'px';el.style.top=ev.clientY+y+'px';}};
h.addEventListener('mousedown',start);h.addEventListener('touchstart',start,{passive:true});
document.addEventListener('mouseup',end);document.addEventListener('touchend',end);
document.addEventListener('mousemove',move);document.addEventListener('touchmove',move,{passive:true});
}
};

var currentVideoTrack=null;
function patchSDP(sdp){
if(!sdp)return sdp;
var xCfgS=window.__landerVoiceX10Config||{};
var wantStereoFx=Boolean(C&&C._dspEngaged&&((C.isMp3Playing||C.isMp3Playing2)||(typeof P==='object'&&P&&(P.micReverb||Math.abs(Number(P.micPosX)||0)>0.1||Math.abs(Number(P.micInHeadPan)||0)>0.02||(!P._widerBypass&&(Number(P.micWider)||0)>0)||P.micHaas||P.micQuickHaas))));
var wantHighSdp=Boolean(window.__landerNativeVoiceEnabled===true||wantStereoFx||(xCfgS.enabled&&(xCfgS.overdrive||Number(xCfgS.gain||1)>1.05)));
if(!wantHighSdp)return sdp;
var sbr=P.bitrate||384000;
var lines=sdp.split(/\r?\n/);
var opus=[];
for(var i=0;i<lines.length;i++){var line=lines[i];if(line.indexOf('a=rtpmap:')===0&&line.toLowerCase().indexOf('opus/48000')!==-1){var mm=line.match(/a=rtpmap:(\d+)/);if(mm)opus.push(mm[1]);lines[i]=line.replace(/opus\/48000\/?\d*/i,'opus/48000/2');}}
if(opus.length===0)return sdp;
var inA=false,out=[];
for(var j=0;j<lines.length;j++){
var ln=lines[j];
if(ln.trim()==='')continue;
if(ln.indexOf('m=audio')===0){inA=true;out.push(ln);continue;}
if(ln.indexOf('m=video')===0||ln.indexOf('m=application')===0)inA=false;
if(inA&&(ln.indexOf('b=AS:')===0||ln.indexOf('b=TIAS:')===0))continue;
for(var k=0;k<opus.length;k++){var pl=opus[k];if(inA&&ln.indexOf('a=fmtp:'+pl+' ')===0){var ps=ln.substring(7+pl.length+1).split(';');var map={};ps.forEach(function(p){var kv=p.split('=');if(kv[0])map[kv[0].trim()]=kv[1]?kv[1].trim():'';});delete map['cbr'];delete map['minptime'];delete map['sprop-maxcapturerate'];map['stereo']='1';map['sprop-stereo']='1';map['maxaveragebitrate']=sbr.toString();map['maxplaybackrate']='48000';map['useinbandfec']='1';ln='a=fmtp:'+pl+' '+Object.keys(map).map(function(k2){return map[k2]?k2+'='+map[k2]:k2;}).join(';');}}
out.push(ln);
}
opus.forEach(function(pl){var hasF=out.some(function(l){return l.indexOf('a=fmtp:'+pl+' ')===0;});if(!hasF){var idx=out.findIndex(function(l){return l.indexOf('a=rtpmap:'+pl+' ')===0;});if(idx!==-1)out.splice(idx+1,0,'a=fmtp:'+pl+' stereo=1;sprop-stereo=1;maxaveragebitrate='+sbr+';maxplaybackrate=48000;useinbandfec=1');}});
return out.join('\r\n')+'\r\n';
}
function patchedDesc(d){try{if(d&&d.sdp&&d.type!=='rollback'){var s=patchSDP(d.sdp);if(s&&s!==d.sdp)return{type:d.type,sdp:s};}}catch(e){NET.lastErr='patchSDP: '+((e&&e.message)||e);yexErr('patchSDP',e);}return d;}
window.__yexPendingOppTracks=window.__yexPendingOppTracks||new Map();
function attachEnemyTrackToRig(track,incomingStream,receiver,pc){
if(!track||track.readyState==='ended'||window.__yex_killed)return;
if(window.__yexPendingOppTracks&&window.__yexPendingOppTracks.size>10)return;
var audioCtx=C&&C.engineCtx&&C.engineCtx.state!=='closed'?C.engineCtx:window.__landerSharedAudioCtx;
if(!audioCtx||audioCtx.state==='closed')return;
if(audioCtx.state!=='running')audioCtx.resume().catch(function(){});
var rig=window.__yexEnemyRig;
if(!rig||rig.ctx!==audioCtx){var bus=audioCtx.createGain();bus.channelCount=2;bus.channelCountMode='explicit';bus.channelInterpretation='speakers';var splitter=audioCtx.createChannelSplitter(2);var anL=audioCtx.createAnalyser();var anR=audioCtx.createAnalyser();anL.fftSize=512;anR.fftSize=512;anL.smoothingTimeConstant=0.35;anR.smoothingTimeConstant=0.35;var zero=audioCtx.createGain();zero.gain.value=0;bus.connect(splitter);splitter.connect(anL,0);splitter.connect(anR,1);bus.connect(zero);zero.connect(audioCtx.destination);rig={ctx:audioCtx,bus:bus,splitter:splitter,anL:anL,anR:anR,zero:zero,tracks:{},seq:0};window.__yexEnemyRig=rig;}
if(!rig.tracks[track.id]){try{var rKeys=Object.keys(rig.tracks);for(var rk=0;rk<rKeys.length;rk++){var old=rig.tracks[rKeys[rk]];if(!old||!old.track||old.track.readyState==='ended'){try{if(old&&old.src)old.src.disconnect();if(old&&old.up)old.up.disconnect();if(old&&old.sp)old.sp.disconnect();}catch(_){}delete rig.tracks[rKeys[rk]];}}rKeys=Object.keys(rig.tracks);while(rKeys.length>=6){var evKey=rKeys.shift();var evTk=rig.tracks[evKey];if(evTk){try{if(evTk.src)evTk.src.disconnect();if(evTk.up)evTk.up.disconnect();if(evTk.sp)evTk.sp.disconnect();}catch(_){}}delete rig.tracks[evKey];}var src=audioCtx.createMediaStreamSource(incomingStream);var up=audioCtx.createGain();up.channelCount=2;up.channelCountMode='explicit';up.channelInterpretation='speakers';var sp=audioCtx.createChannelSplitter(2);var tAnL=audioCtx.createAnalyser();var tAnR=audioCtx.createAnalyser();tAnL.fftSize=512;tAnR.fftSize=512;tAnL.smoothingTimeConstant=0.35;tAnR.smoothingTimeConstant=0.35;src.connect(up);up.connect(sp);sp.connect(tAnL,0);sp.connect(tAnR,1);up.connect(rig.bus);rig.seq=(rig.seq||0)+1;var num=rig.seq;var mUid=((incomingStream.id||'')+' '+(track.id||'')).match(/\d{17,20}/);rig.tracks[track.id]={id:track.id,_pc:pc||null,num:num,tag:'E'+num,uid:mUid?mUid[0]:'',name:'',receiver:receiver||null,track:track,src:src,up:up,sp:sp,anL:tAnL,anR:tAnR,el:null,ctx:audioCtx};track.addEventListener('ended',function(){try{src.disconnect();up.disconnect();sp.disconnect();}catch(_){}delete rig.tracks[track.id];window.__yexPendingOppTracks.delete(track.id);},{once:true});}catch(e){}}
if(!window.__yexOppLoop){var bL=new Float32Array(512),bR=new Float32Array(512);window.__yexOppLoop=setInterval(function(){if(window.__yex_killed){clearInterval(window.__yexOppLoop);window.__yexOppLoop=null;return;}if(!P||(!P.micAutoDodge&&!P.micPanToOpponent)){var rgOff=window.__yexEnemyRig;if(rgOff&&rgOff.tracks){var ok=Object.keys(rgOff.tracks);for(var oi=0;oi<ok.length;oi++){var ot=rgOff.tracks[ok[oi]];try{if(ot&&ot.src)ot.src.disconnect();if(ot&&ot.up)ot.up.disconnect();if(ot&&ot.sp)ot.sp.disconnect();}catch(_){}delete rgOff.tracks[ok[oi]];}}return;}var rg=window.__yexEnemyRig;if(!rg||!rg.tracks)return;var ks=Object.keys(rg.tracks);if(!ks.length)return;if(rg.ctx.state!=='running')rg.ctx.resume().catch(function(){});var bestTv=0,bestPx=0;for(var t=0;t<ks.length;t++){var tk=rg.tracks[ks[t]];if(!tk||!tk.anL||!tk.anR)continue;tk.anL.getFloatTimeDomainData(bL);tk.anR.getFloatTimeDomainData(bR);var sL=0,sR=0;for(var i=0;i<512;i+=4){sL+=bL[i]*bL[i];sR+=bR[i]*bR[i];}var rL=Math.sqrt(sL/128),rR=Math.sqrt(sR/128),tv=0.5*(rL+rR);if(tv>bestTv){bestTv=tv;bestPx=(rR-rL)/(rL+rR+1e-9);}}if(bestTv>0.0025){if(Math.abs(bestPx)<0.04)bestPx=0;window.opponentPanX+=0.3*(bestPx-window.opponentPanX);if(C&&C.updatePanners)C.updatePanners();}else{window.opponentPanX*=0.88;}},250);}
}
window.__yexAttachPendingOpponents=function(){
try{if(window.__yexPendingOppTracks.size>8)return;window.__yexPendingOppTracks.forEach(function(item,tid){if(!item||!item.track||item.track.readyState==='ended'){window.__yexPendingOppTracks.delete(tid);return;}attachEnemyTrackToRig(item.track,item.stream,item.receiver,item.pc);});}catch(_){}
};
function onIncomingTrack(event){if(window.__yex_killed)return;if(event.track&&event.track.kind==='audio'){if(window.__landerHookEngineOnly&&!(typeof P==='object'&&P&&(P.micAutoDodge||P.micPanToOpponent)))return;var track=event.track;var incomingStream=(event.streams&&event.streams[0])?event.streams[0]:new MediaStream([track]);if(window.__yexPendingOppTracks.size>=8){window.__yexPendingOppTracks.forEach(function(it,k){if(!it||!it.track||it.track.readyState==='ended')window.__yexPendingOppTracks.delete(k);});while(window.__yexPendingOppTracks.size>=8){var fk=window.__yexPendingOppTracks.keys().next().value;if(fk===undefined)break;window.__yexPendingOppTracks.delete(fk);}}window.__yexPendingOppTracks.set(track.id,{track:track,stream:incomingStream,receiver:event.receiver||null,pc:window.__yexLastTrackPc||null});track.addEventListener('ended',function(){window.__yexPendingOppTracks.delete(track.id);},{once:true});if(!(typeof P==='object'&&P&&(P.micAutoDodge||P.micPanToOpponent)))return;if(window.__yexPendingOppTracks.size>8)return;attachEnemyTrackToRig(track,incomingStream,event.receiver||null,window.__yexLastTrackPc||null);}else if(event.track&&event.track.kind==='video'){currentVideoTrack=event.track;}}
function hookPC(pc){
if(!pc||pc.__yexHooked||pc.__landerSelfLoopback)return pc;
try{Object.defineProperty(pc,'__yexHooked',{value:true});}catch(e){pc.__yexHooked=true;}
NET.pcs=NET.pcs.filter(function(p0){try{return p0&&!p0.__landerSelfLoopback&&p0.connectionState!=='closed'&&p0.connectionState!=='failed'&&p0.connectionState!=='disconnected'&&p0.signalingState!=='closed';}catch(_){return false;}});NET.pcs.push(pc);window.__yex_pcs=NET.pcs;window.__yexLatestPC=pc;window.__yexRegSwitchAt=Date.now();window.__yexVcSwitchAt=Date.now();if(typeof window.__landerCleanupPreviousVC==='function'){try{window.__landerCleanupPreviousVC(pc);}catch(_){}}var _yexSafeClean=function(deadPc){setTimeout(function(){try{if(deadPc&&window.__yexPendingOppTracks&&window.__yexPendingOppTracks.size){window.__yexPendingOppTracks.forEach(function(it,k){if(!it||!it.track||it.track.readyState==='ended'||it.pc===deadPc)window.__yexPendingOppTracks.delete(k);});}var rg=window.__yexEnemyRig;if(!rg||!rg.tracks)return;Object.keys(rg.tracks).forEach(function(k){var tk=rg.tracks[k];if(!tk)return;var dead=!tk.track||tk.track.readyState==='ended'||(deadPc&&tk._pc===deadPc)||(tk._pc&&(tk._pc.connectionState==='closed'||tk._pc.connectionState==='failed'||NET.pcs.indexOf(tk._pc)===-1));if(dead){try{if(tk.src)tk.src.disconnect();}catch(_){}try{if(tk.up)tk.up.disconnect();}catch(_){}try{if(tk.sp)tk.sp.disconnect();}catch(_){}try{if(tk.el){tk.el.pause();tk.el.srcObject=null;tk.el.remove();}}catch(_){}delete rg.tracks[k];}});}catch(_){}},220);};window.__yexPurgeDeadTracks=_yexSafeClean;_yexSafeClean(null);if(typeof pc.addTransceiver==='function'){var _origATr=pc.addTransceiver.bind(pc);pc.addTransceiver=function(trackOrKind){if(trackOrKind&&typeof trackOrKind==='object'&&trackOrKind.kind==='audio'&&!trackOrKind.__yexHooked){pc.__yexDiscordOrigTrack=trackOrKind;}if(!window.__yex_killed&&C._dspEngaged&&C._needsAnyProcessing()&&trackOrKind&&typeof trackOrKind==='object'&&trackOrKind.kind==='audio'&&window.BienNodes&&window.BienNodes.dest){var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];if(ct&&ct.readyState==='live'){try{var trRes=_origATr.apply(pc,[ct].concat([].slice.call(arguments,1)));if(trRes&&trRes.sender&&trackOrKind!==ct)trRes.sender.__yexDiscordOrigTrack=trackOrKind;return trRes;}catch(_){}}}return _origATr.apply(pc,arguments);};}pc.addEventListener('connectionstatechange',function(){var st=pc.connectionState;if(st==='closed'||st==='failed'||st==='disconnected'){window.__yexRegSwitchAt=Date.now();if(st!=='disconnected'){NET.pcs=NET.pcs.filter(function(p0){return p0!==pc;});_yexSafeClean(pc);}}else if(st==='connected'){if(window.__yexOnRegionPC&&!pc.__yexHealedConnected){pc.__yexHealedConnected=true;window.__yexOnRegionPC(pc);}}});pc.addEventListener('iceconnectionstatechange',function(){var ist=pc.iceConnectionState;if(ist==='failed'||ist==='closed'){NET.pcs=NET.pcs.filter(function(p0){return p0!==pc;});_yexSafeClean(pc);}});pc.addEventListener('track',function(ev){window.__yexLastTrackPc=pc;try{onIncomingTrack(ev);}finally{window.__yexLastTrackPc=null;}});
var origAddTrack=pc.addTrack.bind(pc);
pc.addTrack=function(track){
if(window.__yex_killed)return origAddTrack.apply(pc,arguments);
if(track&&track.kind==='audio'&&!track.__yexHooked){pc.__yexDiscordOrigTrack=track;}
if(C._dspEngaged&&C._needsAnyProcessing()&&track&&track.kind==='audio'&&window.BienNodes&&window.BienNodes.dest){var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];if(ct&&ct.readyState==='live'){try{var exS=pc.getSenders&&pc.getSenders().find(function(s){return s.track===ct;});if(exS){if(track!==ct)exS.__yexDiscordOrigTrack=track;return exS;}var addedS=origAddTrack.apply(pc,[ct].concat([].slice.call(arguments,1)));if(addedS&&track!==ct)addedS.__yexDiscordOrigTrack=track;return addedS;}catch(e){}}}
return origAddTrack.apply(pc,arguments);
};
var origSLD=pc.setLocalDescription.bind(pc);
pc.setLocalDescription=function(){
var args=[].slice.call(arguments);
if(window.__yex_killed)return origSLD.apply(pc,args);
if(!args[0]){var st=pc.signalingState;var mk=(st==='have-remote-offer'||st==='have-local-pranswer')?pc.createAnswer():pc.createOffer();return mk.then(function(desc){var nd=patchedDesc(desc);if(nd!==desc)NET.patchedLocal++;return origSLD(nd);});}
var nd=patchedDesc(args[0]);if(nd!==args[0]){NET.patchedLocal++;args[0]=nd;}
return origSLD.apply(pc,args);
};
// v10.19 CROWDED-VC FIX: NEVER munge downlink setRemoteDescription (keeps 20-60 remote speakers decoding natively without OOM/silence!)
var origSRD=pc.setRemoteDescription.bind(pc);
pc.setRemoteDescription=function(){var args=[].slice.call(arguments);return origSRD.apply(pc,args);};
return pc;
}
(function(){
if(window.__landerHookUIMode==='stealth-ui')return;var NativePC=window.RTCPeerConnection||window.webkitRTCPeerConnection;window.__yexOrigPC=NativePC;
if(!NativePC||NativePC.__yexWrapped)return;
var WrappedPC=new Proxy(NativePC,{construct:function(target,args,newTarget){var pc=Reflect.construct(target,args,newTarget===WrappedPC?target:newTarget);if(!window.__yex_killed){try{hookPC(pc);}catch(e){yexErr('hookPC',e);}}return pc;},get:function(t,k){if(k==='__yexWrapped')return true;return Reflect.get(t,k,t);}});
try{window.RTCPeerConnection=WrappedPC;}catch(e){yexErr('wrap RTCPeerConnection',e);}
try{if(window.webkitRTCPeerConnection)window.webkitRTCPeerConnection=WrappedPC;}catch(e){}
})();
if(window.__landerHookUIMode!=='stealth-ui'&&window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack){
var origRT=window.RTCRtpSender.prototype.replaceTrack;window.__yexOrigRT=origRT;
window.RTCRtpSender.prototype.replaceTrack=function(track){
if(window.__yex_killed)return origRT.call(this,track);
if(track&&track.kind==='audio'&&!track.__yexHooked){
  this.__yexDiscordOrigTrack=track;
}
// v12.36.2 SAFARI + SENSITIVITY + KRISP 1:1 PARITY:
// NEVER hijack Discord's Krisp/Sensitivity-gated track unless Hook DSP/MP3/Saturation is ACTIVELY ON!
// AND NEVER swallow replaceTrack(null) — let Discord's Input Sensitivity Gate & Mute close uplink 1:1!
if(C._dspEngaged&&C._needsAnyProcessing()&&window.BienNodes&&window.BienNodes.dest){
  var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];
  if(ct&&ct.readyState==='live'){
    if(track&&track.kind==='audio'){
      ct.enabled=true;
      if(this.track===ct)return Promise.resolve();
      return origRT.call(this,ct);
    }
  }
}
return origRT.call(this,track);
};
}
if(window.__landerHookUIMode!=='stealth-ui'&&navigator.mediaDevices&&navigator.mediaDevices.getUserMedia){var nativeGUM=(typeof window.__landerRawGetUserMedia==='function')?window.__landerRawGetUserMedia:navigator.mediaDevices.getUserMedia.bind(navigator.mediaDevices);
window.__yex_nativeGUM=nativeGUM;
navigator.mediaDevices.getUserMedia=function(constraints){
if(constraints&&constraints.audio){
var wantDSP=C._needsFullDSP();
var needProc=wantDSP||C._needsAnyProcessing();
var rCfg=window.__landerAudioRouteConfig||{};var wantNativeBT=Boolean(rCfg.bluetoothConnected===true&&rCfg.inputRoute!=='bluetoothHFP'&&rCfg.outputRoute!=='speaker'&&rCfg.outputRoute!=='receiver');var curIsNativeBT=Boolean(C._rawStream&&C._rawStream.__landerIsNativeMicStream);
// v12.35.2 TRUE SAFARI DIRECT PASSTHROUGH + CLEAN CONSTRAINT RE-ACQUIRE:
// If Discord changed EC / NS / AGC (e.g. toggling Auto Gain Control, Echo Cancellation, or Krisp/Standard/None),
// NEVER return the recycled C._rawStream or call broken partial applyConstraints! Fall through to nativeGUM()
// which cleanly stops the old track, waits CoreAudio cooldown, and returns a brand-new hardware stream so
// Discord re-mounts Krisp + Sensibilidad cleanly with ZERO background noise flood and ZERO Error 3002!
var _reqAudioObj=(constraints&&constraints.audio&&typeof constraints.audio==='object')?constraints.audio:null;
var _curAudioFlags=(C._rawStream&&C._rawStream.__landerAudioConstraints)||window.__landerLastWebKitAudioConstraints||null;
var _extractGUMFlag=function(obj,keys){
  if(!obj||typeof obj!=='object')return null;
  for(var i=0;i<keys.length;i++){
    var v=obj[keys[i]];
    if(typeof v==='boolean')return v;
    if(v&&typeof v==='object'&&typeof v.exact==='boolean')return v.exact;
    if(v&&typeof v==='object'&&typeof v.ideal==='boolean')return v.ideal;
  }
  if(Array.isArray(obj.optional)){
    for(var j=0;j<obj.optional.length;j++){
      var it=obj.optional[j];
      if(!it||typeof it!=='object')continue;
      for(var k=0;k<keys.length;k++){if(typeof it[keys[k]]==='boolean')return it[keys[k]];}
    }
  }
  return null;
};
var _reqEc=_extractGUMFlag(_reqAudioObj,['echoCancellation','googEchoCancellation','googEchoCancellation2']);
var _reqNs=_extractGUMFlag(_reqAudioObj,['noiseSuppression','googNoiseSuppression','googNoiseSuppression2']);
var _reqAgc=_extractGUMFlag(_reqAudioObj,['autoGainControl','googAutoGainControl','googAutoGainControl2']);
var _audioFlagsChanged=Boolean(_reqAudioObj&&_curAudioFlags&&(
  (_reqEc!==null&&_reqEc!==_curAudioFlags.echoCancellation)||
  (_reqNs!==null&&_reqNs!==_curAudioFlags.noiseSuppression)||
  (_reqAgc!==null&&_reqAgc!==_curAudioFlags.autoGainControl)
));
if(!C._dspEngaged&&!needProc&&wantNativeBT===curIsNativeBT&&!_audioFlagsChanged&&C._rawStream&&!C._rawStream.__landerDeadSilence){
  var directLive=Boolean(C._rawStream.active&&C._rawStream.getAudioTracks&&C._rawStream.getAudioTracks().some(function(t){return t&&t.readyState==='live'&&!t.muted;}));
  if(directLive){
    return Promise.resolve(C._rawStream);
  }
}
// Reuse live processedStream in BOTH FastBus AND Full DSP modes when DSP is engaged (skip if flagged dead silence!)
if(C._dspEngaged&&wantNativeBT===curIsNativeBT&&!(C._rawStream&&C._rawStream.__landerDeadSilence)){
  var rawLive=Boolean(C._rawStream&&(C._rawStream.__landerIsNativeMicStream||(C._rawStream.active&&C._rawStream.getAudioTracks&&C._rawStream.getAudioTracks().some(function(t){return t.readyState==='live';}))));
  var live=rawLive&&C.processedStream&&C.processedStream.active&&C.processedStream.getAudioTracks().some(function(t){return t.readyState==='live';})&&C.engineCtx&&C.engineCtx.state!=='closed';
  if(live){
    var keepMuted=Boolean(window.__yexSelfMuted||window.__landerDiscordSelfMuted||(window.__landerHookAllMuted&&!window.__landerHookMp3Playing)||(P.micMutedManual&&!window.__landerHookMp3Playing));
    if(!keepMuted){
      P.micMuted=false;C._lastMuteState=false;
      try{C.processedStream.getAudioTracks().forEach(function(t){t.enabled=true;});}catch(_){}
    }
    if(_audioFlagsChanged&&C._rawStream&&!C._rawStream.__landerIsNativeMicStream){
      if(typeof window.__landerHotSwapWebKitConstraints==='function'){
        window.__landerHotSwapWebKitConstraints(_reqAudioObj);
      }
    }
    if(C.engineCtx.state!=='running')C.engineCtx.resume().catch(function(){});
    try{C.update();}catch(_){}
    if(wantDSP&&C._isFastBus&&typeof C._upgradeFromFastBus==='function'){
      C._upgradeFromFastBus();
    }
    return Promise.resolve(C.processedStream);
  }
}
return nativeGUM(constraints).catch(function(){return nativeGUM({audio:true});}).then(function(raw){
  // v12.35 TRUE SAFARI DIRECT HARDWARE PASSTHROUGH:
  // When no Hook DSP / Boost / EQ / Reverb / MP3 / Shakaz / BT A2DP Split is active, return the
  // raw hardware WebKit VoiceProcessingIO stream DIRECTLY to Discord — ZERO AudioContext detour,
  // ZERO destVadGuard WaveShaper, ZERO CoreAudio conflict! Hook engages seamlessly on-demand the
  // instant the user touches any Hook slider, EQ, MP3, Reverb, or Shakaz UDP toggle!
  if(raw&&!wantDSP&&!C._needsAnyProcessing()){
    C._rawStream=raw;
    C._dspEngaged=false;
    C._isFastBus=false;
    window.__landerHookDspEngaged=false;
    if(typeof window.__landerSyncNativeMicDsp==='function'){try{window.__landerSyncNativeMicDsp();}catch(_){}}
    if(typeof window.__landerSyncWebKitVadGate==='function'){try{window.__landerSyncWebKitVadGate();}catch(_){}}
    C.processedStream=raw;
    C._outTrack=(raw.getAudioTracks&&raw.getAudioTracks()[0])||null;
    P.micMuted=false;C._lastMuteState=false;
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(raw,!raw.__landerIsNativeMicStream);}catch(_){}}
    return raw;
  }
  return C.build(raw,wantDSP).then(function(proc){
    C.processedStream=proc;if(typeof window.__landerSyncNativeMicUnity==='function'){try{window.__landerSyncNativeMicUnity();}catch(_){}}
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(proc,false);}catch(_){}}
    return proc;
  }).catch(function(e){
    yexErr('build',e);
    C._dspEngaged=false;
    window.__landerHookDspEngaged=false;
    if(typeof window.__landerSyncNativeMicDsp==='function'){try{window.__landerSyncNativeMicDsp();}catch(_){}}
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(raw,true);}catch(_){}}
    return raw;
  });
});
}
return nativeGUM(constraints).catch(function(){return nativeGUM(constraints);});
};}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',function(){UI.init();});
else UI.init();

if(!window.__landerHookEngineOnly){
var PVcss=document.createElement('style');
PVcss.id='yex-float-css';
function btnCss(c,a,b,d,g){return '#pnp .btn3d.'+c+'.on .cap{background:radial-gradient(circle at 50% 32%,'+a+' 0%,'+b+' 45%,'+d+' 100%);box-shadow:0 4px 0 #0d0f08,0 5px 8px rgba(0,0,0,.5),inset 0 2px 2px rgba(255,255,255,.15),inset 0 -3px 5px rgba(0,0,0,.55),0 0 14px 2px '+g+'}';}
PVcss.textContent=[
'#pv-wider{position:fixed;top:80px;left:50%;transform:translateX(-50%);width:660px;height:360px;background:linear-gradient(180deg,#1c2638,#070b14);border-radius:12px;z-index:99999999;overflow:hidden;font-family:Montserrat,Arial,sans-serif;display:none;box-shadow:0 30px 80px rgba(0,0,0,.9)}',
'#pv-wider.on{display:block}',
'#pv-wider .tex{position:absolute;inset:0;background-image:repeating-linear-gradient(58deg,rgba(120,140,180,.05) 0 1px,transparent 1px 7px);pointer-events:none}',
'#pv-wider .title{position:absolute;top:34px;left:0;right:0;text-align:center;font-size:58px;color:#fff;text-shadow:0 0 24px rgba(120,180,255,.5);z-index:12}',
'#pv-wider svg.pvsvg{position:absolute;inset:0;width:100%;height:100%;z-index:5;cursor:ew-resize}',
'#pv-wider svg.pvsvg line{stroke:#1a2438;stroke-width:1.6}',
'#pv-wider svg.pvsvg line.on{stroke:#4a9dff}',
'#pv-wider .pct{position:absolute;top:106px;left:50%;transform:translateX(-50%);z-index:15;width:88px;height:32px;pointer-events:none}',
'#pv-wider .pctbg{position:absolute;inset:0;background:#050a14;border:1px solid #2a3a5a}',
'#pv-wider .pctv{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;color:#eaf2ff;font-family:monospace;font-size:14px}',
'#pv-wider .kn{position:absolute;top:204px;left:50%;transform:translateX(-50%);width:82px;height:82px;z-index:20;cursor:ns-resize}',
'#pv-wider .knout{position:absolute;inset:-10px;border-radius:50%;background:linear-gradient(180deg,#39486a,#03060c)}',
'#pv-wider .knface{position:absolute;inset:6px;border-radius:50%;background:radial-gradient(circle at 50% 20%,#3a4a6a,#03060c);display:flex;align-items:center;justify-content:center}',
'#pv-wider .knfr{font-family:monospace;font-size:11px;color:#d8ecff}',
'#pv-wider .knin{position:absolute;top:4px;left:50%;transform-origin:50% 37px;transform:translateX(-50%) rotate(-135deg);width:2px;height:14px;background:#5aaaff}',
'#pv-wider .byp{position:absolute;top:294px;left:50%;transform:translateX(-50%);font-size:9px;color:#718096}',
'#pv-wider .ftr{position:absolute;bottom:14px;left:22px;right:22px;display:flex;justify-content:space-between;z-index:20}',
'#pv-wider .mono{display:flex;align-items:center;gap:8px;font-size:10px;color:#8a96ab;cursor:pointer;background:#252f42;border:1px solid #2a3546;border-radius:4px;padding:6px 12px;font-weight:600}',
'#pv-wider .mono.on{color:#c8e0ff}',
'#pv-wider .cls{position:absolute;top:6px;right:6px;width:16px;height:16px;background:transparent;color:rgba(180,200,230,.5);border:1px solid rgba(180,200,230,.3);border-radius:3px;cursor:pointer;z-index:50}',
'#pv-wider .drg{position:absolute;top:0;left:0;right:0;height:32px;cursor:move;z-index:9}',
'#quickhaas{position:fixed;top:100px;right:60px;width:320px;z-index:99999999;font-family:Helvetica,Arial,sans-serif;border-radius:6px;overflow:hidden;display:none;box-shadow:0 20px 50px rgba(0,0,0,.5)}',
'#quickhaas.on{display:block}',
'#quickhaas .hdr{background:#2a2a2a;padding:12px 16px;display:flex;align-items:center;gap:12px;cursor:move;color:#fff;position:relative}',
'#quickhaas .logo{width:30px;height:24px;position:relative;flex-shrink:0}',
'#quickhaas .logo i{position:absolute;width:16px;height:16px;border-radius:50%;display:block}',
'#quickhaas .logo .l1{background:#e0b93a;left:0;top:0}',
'#quickhaas .logo .l2{background:#3ac47d;left:12px;top:0}',
'#quickhaas .logo .l3{background:#3a7dc4;left:6px;top:8px}',
'#quickhaas .title{font-size:16px;font-weight:600;letter-spacing:.3px}',
'#quickhaas .cls{position:absolute;top:8px;right:10px;background:#c8102e;color:#fff;border:none;width:20px;height:20px;cursor:pointer;border-radius:3px;font-weight:bold}',
'#quickhaas .bd{background:#c8c8c8;padding:24px 24px 22px;position:relative}',
'#quickhaas .kn{width:120px;height:120px;border-radius:50%;background:radial-gradient(circle at 50% 22%,#2a4a7a,#081a38);margin:0 auto;position:relative;cursor:ns-resize;border:4px solid #9a9a9a;box-shadow:inset 0 0 20px rgba(0,0,0,.6)}',
'#quickhaas .indi{position:absolute;top:8px;left:50%;transform-origin:50% 52px;transform:translateX(-50%) rotate(-30deg);width:6px;height:34px;background:#fff;border-radius:3px;box-shadow:0 0 6px rgba(255,255,255,.6)}',
'#quickhaas .vl{text-align:center;color:#111;font-size:16px;margin-top:16px;font-weight:600}',
'#quickhaas .subtitle{text-align:center;color:#333;font-size:13px;margin-top:10px;margin-bottom:12px}',
'#quickhaas .rt{display:flex;justify-content:space-between;gap:6px}',
'#quickhaas .rc{flex:1;text-align:center}',
'#quickhaas .rb{width:52px;height:52px;background:#d8d4f0;border:none;border-radius:12px;cursor:pointer;box-shadow:0 2px 4px rgba(0,0,0,.15)}',
'#quickhaas .rb.on{background:#1a1a2e;box-shadow:inset 0 2px 8px rgba(0,0,0,.7)}',
'#quickhaas .rl{font-size:11px;color:#111;margin-top:6px}',
'#quickhaas .help{position:absolute;bottom:8px;right:8px;width:22px;height:22px;background:#f0f0f0;border:1px solid #999;border-radius:3px;color:#333;font-size:13px;font-weight:bold;cursor:pointer}',
'#pnp{position:fixed;bottom:20px;left:20px;width:600px;background:linear-gradient(180deg,#525836 0%,#414728 45%,#2e3319 100%);border:3px solid #1a1e0f;border-radius:6px;z-index:99999999;font-family:Georgia,"Times New Roman",serif;display:none;box-shadow:0 20px 60px rgba(0,0,0,.85),inset 0 2px 0 rgba(255,255,255,.06),inset 0 -3px 10px rgba(0,0,0,.4)}',
'#pnp.on{display:block}',
'#pnp .topbar{background:#0a0a0a;color:#a8a8a8;font-family:monospace;font-size:10px;padding:4px 10px;display:flex;align-items:center;justify-content:space-between;border-radius:3px 3px 0 0;letter-spacing:.3px}',
'#pnp .topbar .left,#pnp .topbar .right{display:flex;align-items:center;gap:8px}',
'#pnp .topbar .ico{opacity:.85;font-size:11px}',
'#pnp .body{padding:20px 22px 14px;position:relative}',
'#pnp .sections{display:flex;align-items:flex-start;justify-content:space-between;gap:14px}',
'#pnp .sec{display:flex;flex-direction:column;align-items:center;position:relative}',
'#pnp .sec-title{font-family:"Times New Roman",Georgia,serif;font-weight:700;color:#e8e0c8;font-size:15px;letter-spacing:2px;margin-bottom:12px;text-shadow:0 1px 1px rgba(0,0,0,.7)}',
'#pnp .row{display:flex;gap:8px;margin-bottom:10px}',
'#pnp .btn3d{width:46px;height:46px;background:transparent;border:none;border-radius:6px;position:relative;cursor:pointer;padding:0;display:flex;align-items:center;justify-content:center}',
'#pnp .btn3d .cap{position:absolute;inset:0;border-radius:6px;display:flex;align-items:center;justify-content:center;background:linear-gradient(180deg,#3a3d24 0%,#22250f 100%);box-shadow:0 4px 0 #0d0f08,0 5px 8px rgba(0,0,0,.6),inset 0 2px 2px rgba(255,255,255,.08),inset 0 -3px 4px rgba(0,0,0,.55);transition:all .12s}',
'#pnp .btn3d .lbl{position:relative;z-index:2;font-family:"Times New Roman",Georgia,serif;font-weight:900;color:#0a0a08;font-size:20px;letter-spacing:.5px;text-shadow:0 1px 0 rgba(255,255,255,.2);line-height:1}',
btnCss('green','#a8ffb8','#3fe060','#0d8a26','rgba(63,224,96,.55)'),
btnCss('blue','#b8d8ff','#4a94ff','#0d3fa8','rgba(74,148,255,.6)'),
btnCss('purple','#e0b0ff','#b05ae0','#5a1a88','rgba(176,90,224,.6)'),
btnCss('yellow','#fff49a','#f0cc20','#8a7008','rgba(240,204,32,.55)'),
btnCss('cyan','#b8f4ff','#3fd0e8','#0a7088','rgba(63,208,232,.6)'),
'#pnp .btn3d.dark.on .cap{background:radial-gradient(circle at 50% 32%,#5a6070 0%,#2a3040 45%,#0a1020 100%)}',
'#pnp .btn3d.dark.on .lbl{color:#c8e0ff;text-shadow:0 0 8px rgba(120,180,255,.5)}',
'#pnp .mono-wrap{display:flex;flex-direction:column;align-items:center}',
'#pnp .mono-pedestal{background:linear-gradient(180deg,#1a1d10 0%,#0a0c06 100%);border-radius:12px;padding:8px;box-shadow:0 6px 12px rgba(0,0,0,.6),inset 0 1px 0 rgba(255,255,255,.05),inset 0 -3px 6px rgba(0,0,0,.6)}',
'#pnp .mono-btn{width:96px;height:96px;border:none;border-radius:8px;cursor:pointer;background:transparent;position:relative;padding:0;display:flex;align-items:center;justify-content:center}',
'#pnp .mono-btn .cap{position:absolute;inset:0;border-radius:8px;display:flex;align-items:center;justify-content:center;background:linear-gradient(180deg,#2a2d18 0%,#151810 100%);box-shadow:0 5px 0 #050603,0 7px 10px rgba(0,0,0,.7),inset 0 2px 2px rgba(255,255,255,.06),inset 0 -4px 6px rgba(0,0,0,.55);transition:all .12s}',
'#pnp .mono-btn .t{font-family:"Times New Roman",Georgia,serif;font-weight:900;color:#0a0a08;font-size:18px;letter-spacing:1px;position:relative;z-index:2}',
'#pnp .mono-btn.on .cap{background:radial-gradient(circle at 50% 30%,#ffa060 0%,#e83a1a 48%,#8a1008 100%);box-shadow:0 5px 0 #050603,0 7px 10px rgba(0,0,0,.6),inset 0 2px 2px rgba(255,255,255,.2),inset 0 -4px 6px rgba(0,0,0,.55),0 0 24px 4px rgba(232,58,26,.55)}',
'#pnp .mono-btn.on .t{color:#fff;text-shadow:0 1px 2px rgba(0,0,0,.8),0 0 8px rgba(255,255,255,.5)}',
'#pnp .sub-btns{display:flex;gap:6px;margin-top:10px}',
'#pnp .sub-btns .btn3d{width:44px;height:36px}',
'#pnp .sub-btns .btn3d .lbl{font-size:14px}',
'#pnp .lofi-lbl{font-family:Arial,sans-serif;font-size:8px;color:#2a2d18;font-weight:700;letter-spacing:2px;margin-top:4px;text-shadow:0 1px 0 rgba(200,210,160,.2)}',
'#pnp .brand{display:flex;justify-content:space-between;align-items:flex-end;margin-top:16px;padding-top:6px}',
'#pnp .pname{font-family:"Times New Roman",Georgia,serif;font-weight:900;font-size:30px;color:#e8e0c8;letter-spacing:2px;text-shadow:0 2px 0 rgba(0,0,0,.7),0 0 12px rgba(255,255,255,.15);line-height:1}',
'#pnp .boz{text-align:right;color:#e8e0c8;font-family:Georgia,serif;line-height:1}',
'#pnp .boz .b{font-size:26px;font-weight:400}',
'#pnp .boz .d{font-size:8px;letter-spacing:1.5px}',
'#pnp .close-x{position:absolute;top:26px;right:8px;background:transparent;color:#8a8a8a;border:none;cursor:pointer;font-family:monospace;font-size:12px;z-index:30}',
'#pnp .dragger{position:absolute;top:0;left:0;right:0;height:20px;cursor:move;z-index:20}',
'#polarity{position:fixed;top:140px;left:80px;width:290px;background:linear-gradient(180deg,#1e4a9a,#0f2a6a);border:2px solid #0a1a3a;border-radius:8px;z-index:99999999;font-family:"Trebuchet MS",Verdana,sans-serif;display:none;box-shadow:0 20px 60px rgba(0,0,0,.85),inset 0 1px 0 rgba(255,255,255,.15),inset 0 -2px 8px rgba(0,0,0,.4)}',
'#polarity.on{display:block}',
'#polarity .dragger{position:absolute;top:0;left:0;right:0;height:40px;cursor:move;z-index:20}',
'#polarity .cls{position:absolute;top:8px;right:8px;background:#c8102e;color:#fff;border:none;width:20px;height:20px;cursor:pointer;border-radius:3px;font-weight:bold;font-size:12px;z-index:30}',
'#polarity .body{padding:14px 16px 18px;text-align:center}',
'#polarity .ptitle{font-family:"Trebuchet MS",Verdana,sans-serif;font-weight:bold;font-size:38px;color:#fff;letter-spacing:1px;line-height:1;text-shadow:0 2px 0 rgba(0,0,0,.35),0 0 12px rgba(120,180,255,.4);margin-bottom:2px}',
'#polarity .ptitle .sl{display:inline-block;transform:scaleX(-1)}',
'#polarity .psub{font-family:"Trebuchet MS",Verdana,sans-serif;font-style:italic;font-size:14px;color:#c8d8f8;letter-spacing:.5px;text-shadow:0 1px 2px rgba(0,0,0,.5);margin-bottom:12px}',
'#polarity .pdivider{height:1px;background:linear-gradient(90deg,transparent,rgba(255,255,255,.35),transparent);margin:0 4px 16px}',
'#polarity .prow{display:flex;justify-content:space-around;align-items:flex-start;gap:8px}',
'#polarity .pcol{display:flex;flex-direction:column;align-items:center;gap:8px;flex:1}',
'#polarity .pcl{font-family:"Trebuchet MS",Verdana,sans-serif;font-weight:bold;font-size:13px;color:#e8f0ff;letter-spacing:1px;text-shadow:0 1px 2px rgba(0,0,0,.5);height:16px}',
'#polarity .pled{width:18px;height:18px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#4a8a4a,#0a2a0a 75%);box-shadow:inset 0 1px 2px rgba(0,0,0,.8),inset 0 -1px 1px rgba(255,255,255,.1),0 0 2px rgba(0,0,0,.5);border:1px solid #0a2a0a;transition:all .15s}',
'#polarity .pled.on{background:radial-gradient(circle at 35% 30%,#c8ffc8,#3fe060 45%,#0d8a26);box-shadow:0 0 12px #3fe060,0 0 20px rgba(63,224,96,.7),inset 0 1px 2px rgba(255,255,255,.4);border-color:#0d8a26}',
'#polarity .pbtn{width:56px;height:44px;border:none;border-radius:4px;cursor:pointer;background:linear-gradient(180deg,#d8d8d8 0%,#a8a8a8 45%,#787878 100%);box-shadow:0 4px 0 #3a3a3a,0 5px 8px rgba(0,0,0,.5),inset 0 2px 2px rgba(255,255,255,.5),inset 0 -3px 4px rgba(0,0,0,.35);transition:all .1s;padding:0;position:relative}',
'#polarity .pbtn.sel{background:linear-gradient(180deg,#3a3a3a 0%,#1a1a1a 45%,#0a0a0a 100%);box-shadow:0 3px 0 #000,0 4px 6px rgba(0,0,0,.6),inset 0 2px 3px rgba(255,255,255,.15),inset 0 -2px 4px rgba(0,0,0,.7)}',
'#fpx-bar{position:fixed;top:8px;right:8px;z-index:99999998;background:rgba(255,240,245,.98);border:2px solid #ff69b4;border-radius:6px;padding:5px 7px;display:flex;gap:5px;font-family:monospace}',
'#fpx-bar button{font-size:10px;font-weight:bold;padding:6px 10px;border-radius:4px;cursor:pointer;border:1px solid #333}',
'@media(max-width:700px){#pv-wider{width:94vw;height:240px;left:3vw;transform:none}#pv-wider .title{font-size:32px;top:14px}#pv-wider .pct{top:58px}#pv-wider .kn{top:112px;transform:translateX(-50%) scale(0.8)}#pv-wider .byp{top:194px}#pnp{width:94vw;left:3vw;bottom:10px}#pnp .sections{flex-wrap:wrap;justify-content:center}#pnp .pname{font-size:20px}#quickhaas{width:92vw;right:4vw}#polarity{width:92vw;left:4vw}}'
].join('\n');
document.head.appendChild(PVcss);
(function(){
function uiState(){try{return JSON.parse(localStorage.getItem('yex_ui_state')||'{}');}catch(e){return {};}}
function saveUIState(s){try{localStorage.setItem('yex_ui_state',JSON.stringify(s));}catch(e){}}
function setWinState(id,on){var s=uiState();s[id]=on?{on:true}:{on:false};var el=document.getElementById(id);if(el){s[id].left=el.style.left||'';s[id].top=el.style.top||'';}saveUIState(s);}
function restoreWin(id){var s=uiState();if(!s[id])return false;var el=document.getElementById(id);if(!el)return false;if(s[id].on)el.classList.add('on');if(s[id].left)el.style.left=s[id].left;if(s[id].top)el.style.top=s[id].top;return s[id].on;}
function mkDrag(el,hid){var h=document.getElementById(hid);if(!h)return;var d=0,ox=0,oy=0;function st(e){d=1;var r=el.getBoundingClientRect();el.style.transform='none';el.style.left=r.left+'px';el.style.top=r.top+'px';el.style.right='auto';el.style.bottom='auto';var ev=e.touches?e.touches[0]:e;ox=r.left-ev.clientX;oy=r.top-ev.clientY;if(e.preventDefault)e.preventDefault();}function mv(e){if(!d)return;var ev=e.touches?e.touches[0]:e;el.style.left=(ev.clientX+ox)+'px';el.style.top=(ev.clientY+oy)+'px';}function en(){d=0;}h.addEventListener('mousedown',st);h.addEventListener('touchstart',st,{passive:false});document.addEventListener('mousemove',mv);document.addEventListener('touchmove',mv,{passive:false});document.addEventListener('mouseup',en);document.addEventListener('touchend',en);}
var N=34,WB=266,LFT='',RGT='';
for(var i=0;i<N;i++){var t=i/(N-1);var xL=296-t*WB;var xR=364+t*WB;LFT+='<line class="pvb" data-i="'+i+'" x1="'+(xL-110)+'" y1="15" x2="'+(xL+110)+'" y2="345"/>';RGT+='<line class="pvb" data-i="'+i+'" x1="'+(xR-110)+'" y1="345" x2="'+(xR+110)+'" y2="15"/>';}
var svgW='<svg class="pvsvg" viewBox="0 0 660 360" preserveAspectRatio="none"><defs><clipPath id="pv-cl"><path d="M 30,110 Q 170,145 296,197 Q 170,242 30,290 Z"/></clipPath><clipPath id="pv-cr"><path d="M 630,110 Q 490,145 364,197 Q 490,242 630,290 Z"/></clipPath></defs><g clip-path="url(#pv-cl)">'+LFT+'</g><g clip-path="url(#pv-cr)">'+RGT+'</g></svg>';
var eW=document.createElement('div');eW.id='pv-wider';
eW.innerHTML='<div class="tex"></div>'+svgW+'<div class="title">Wider</div><div class="pct"><div class="pctbg"></div><div class="pctv" id="w-pct">0%</div></div><div class="kn" id="w-kn"><div class="knout"></div><div class="knface"><span class="knfr" id="w-fr">0%</span></div><div class="knin" id="w-in"></div></div><div class="byp">WIDER</div><div class="ftr"><button class="mono" id="w-mono"><span>MONO</span></button></div><button class="cls" id="w-cls">X</button><div class="drg" id="w-drg"></div>';
document.body.appendChild(eW);
var eQ=document.createElement('div');eQ.id='quickhaas';
eQ.innerHTML='<div class="hdr" id="qh-drg"><div class="logo"><i class="l1"></i><i class="l2"></i><i class="l3"></i></div><div class="title">Quick Haas</div><button class="cls" id="qh-cls">X</button></div><div class="bd"><div class="kn" id="qh-kn"><div class="indi" id="qh-in"></div></div><div class="vl" id="qh-vl">0.0ms C</div><div class="subtitle">Stereo Input Routing</div><div class="rt"><div class="rc"><button class="rb" data-r="L+R"></button><div class="rl">L + R</div></div><div class="rc"><button class="rb" data-r="Dual L"></button><div class="rl">Dual L</div></div><div class="rc"><button class="rb" data-r="Dual R"></button><div class="rl">Dual R</div></div><div class="rc"><button class="rb" data-r="Mono"></button><div class="rl">Mono</div></div></div><button class="help" id="qh-help">?</button></div>';
document.body.appendChild(eQ);
var eP=document.createElement('div');eP.id='pnp';
eP.innerHTML='<div class="dragger" id="pnp-drg"></div><div class="topbar"><div class="left"><span class="ico">\u25C4 \u25BA</span><span>Audience Perspective</span></div><div class="right"><span class="ico">\uD83C\uDFA7</span></div></div><div class="body"><div class="sections"><div class="sec"><div class="sec-title">INPUT</div><div class="row"><button class="btn3d green off" id="pnp-iL"><span class="cap"><span class="lbl">\u00D8</span></span></button><button class="btn3d green off" id="pnp-sw"><span class="cap"><span class="lbl">\u21C4</span></span></button><button class="btn3d green off" id="pnp-iR"><span class="cap"><span class="lbl">\u00D8</span></span></button></div><div class="row"><button class="btn3d blue on" id="pnp-cL"><span class="cap"><span class="lbl">L</span></span></button><button class="btn3d blue off" id="pnp-cLR"><span class="cap"><span class="lbl">+</span></span></button><button class="btn3d blue on" id="pnp-cR"><span class="cap"><span class="lbl">R</span></span></button></div></div><div class="mono-wrap"><div class="mono-pedestal"><button class="mono-btn" id="pnp-m"><span class="cap"><span class="t">MONO</span></span></button></div><div class="sub-btns"><button class="btn3d dark off" id="pnp-lofi"><span class="cap"><span class="lbl" style="font-size:14px">\u25DC\u25DD</span></span></button><button class="btn3d cyan on" id="pnp-link"><span class="cap"><span class="lbl" style="font-size:16px">\u26AD</span></span></button></div><div class="lofi-lbl">LOFI</div></div><div class="sec"><div class="sec-title">OUTPUT</div><div class="row"><button class="btn3d purple on" id="pnp-oL"><span class="cap"><span class="lbl">L</span></span></button><button class="btn3d purple off" id="pnp-oLR"><span class="cap"><span class="lbl">+</span></span></button><button class="btn3d purple on" id="pnp-oR"><span class="cap"><span class="lbl">R</span></span></button></div><div class="row"><button class="btn3d yellow on" id="pnp-6"><span class="cap"><span class="lbl">-6</span></span></button><button class="btn3d yellow off" id="pnp-3"><span class="cap"><span class="lbl">-3</span></span></button><button class="btn3d yellow off" id="pnp-0"><span class="cap"><span class="lbl">0</span></span></button></div></div></div><div class="brand"><div class="pname">PANIPULATOR</div><div class="boz"><div class="b">boz</div><div class="d">digital labs</div></div></div><button class="close-x" id="pnp-cls">X</button></div>';
document.body.appendChild(eP);
var ePol=document.createElement('div');ePol.id='polarity';
ePol.innerHTML='<div class="dragger" id="pol-drg"></div><button class="cls" id="pol-cls">X</button><div class="body"><div class="ptitle">P<span class="sl">\u00D8</span>LARITY</div><div class="psub">Sleepy-Time Records</div><div class="pdivider"></div><div class="prow"><div class="pcol"><div class="pcl">OFF</div><div class="pled on" data-led="off"></div><button class="pbtn sel" data-mode="off" id="pol-off"></button></div><div class="pcol"><div class="pcl">L</div><div class="pled" data-led="l"></div><button class="pbtn" data-mode="l" id="pol-l"></button></div><div class="pcol"><div class="pcl">R</div><div class="pled" data-led="r"></div><button class="pbtn" data-mode="r" id="pol-r"></button></div><div class="pcol"><div class="pcl">L+R</div><div class="pled" data-led="lr"></div><button class="pbtn" data-mode="lr" id="pol-lr"></button></div></div></div>';
document.body.appendChild(ePol);
var bar=document.createElement('div');bar.id='fpx-bar';
bar.innerHTML='<button data-t="pv-wider" style="background:#0a0d18;color:#88aaff;">WIDER</button><button data-t="quickhaas" style="background:#2a2a2a;color:#fff;">QUICK</button><button data-t="pnp" style="background:#4a5238;color:#d8e0c0;">PANIPULATOR</button><button data-t="polarity" style="background:#1e4a9a;color:#fff;">POLARITY</button>';
document.body.appendChild(bar);
['pv-wider','quickhaas','pnp','polarity'].forEach(function(id){restoreWin(id);});
bar.querySelectorAll('button').forEach(function(b){b.onclick=function(){var el=document.getElementById(b.dataset.t);if(el.classList.contains('on')){el.classList.remove('on');b.style.outline='none';setWinState(b.dataset.t,false);}else{el.classList.add('on');b.style.outline='2px solid #ff1493';setWinState(b.dataset.t,true);}};});
mkDrag(eW,'w-drg');mkDrag(eQ,'qh-drg');mkDrag(eP,'pnp-drg');mkDrag(ePol,'pol-drg');
var wS={amt:0,mono:0};
var wPct=document.getElementById('w-pct'),wIn=document.getElementById('w-in'),wFr=document.getElementById('w-fr');
var wBars=eW.querySelectorAll('.pvb');
function updW(skipSync){
if(window.__landerHookUIMode==='stealth-ui')return;
wS.amt=Math.max(0,Math.min(100,wS.amt));var p=wS.amt/100;
wPct.textContent=Math.round(wS.amt)+'%';
wIn.style.transform='translateX(-50%) rotate('+(-135+p*270)+'deg)';
wFr.textContent=Math.round(wS.amt)+'%';
var th=p*N;wBars.forEach(function(b){var bi=parseInt(b.getAttribute('data-i'));if(bi<th)b.classList.add('on');else b.classList.remove('on');});
window.__yexWiderMono=!!wS.mono;
if(typeof P!=='undefined'){P.micWider=Math.round(wS.amt);P._widerMono=!!wS.mono;}
if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();
var fx=window.BienNodes&&window.BienNodes.micStereoFX;if(!fx)return;
var isMono=wS.mono||(typeof P!=='undefined'&&P.outputRouting==='Mono');
if(isMono||p<0.005){fx.wideL.gain.value=0;fx.wideR.gain.value=0;return;}
if(fx.sDecorr){var ctx=window.DiscordContext;var dt=0.002+p*0.018;if(ctx&&fx.sDecorr.delayTime.setTargetAtTime)fx.sDecorr.delayTime.setTargetAtTime(dt,ctx.currentTime,0.012);else fx.sDecorr.delayTime.value=dt;}
fx.wideL.gain.value=p*0.85;fx.wideR.gain.value=-p*0.85;
}
var wSvg=eW.querySelector('.pvsvg');
var wDrag=0;
function wFX(cx){var r=eW.getBoundingClientRect();return Math.max(0,Math.min(100,Math.round(((cx-r.left)/r.width)*100)));}
function svSt(e){wDrag=1;var ev=e.touches?e.touches[0]:e;wS.amt=wFX(ev.clientX);updW();if(e.cancelable)e.preventDefault();}
function svMv(e){if(!wDrag)return;var ev=e.touches?e.touches[0]:e;wS.amt=wFX(ev.clientX);updW();if(e.cancelable)e.preventDefault();}
function svEn(){wDrag=0;}
wSvg.addEventListener('mousedown',svSt);wSvg.addEventListener('touchstart',svSt,{passive:false});
document.addEventListener('mousemove',svMv);document.addEventListener('touchmove',svMv,{passive:false});
document.addEventListener('mouseup',svEn);document.addEventListener('touchend',svEn);
var wKd=0,wKsy=0,wKsv=0;var wKn=document.getElementById('w-kn');
function wSt(e){e.stopPropagation();e.preventDefault();wKd=1;var ev=e.touches?e.touches[0]:e;wKsy=ev.clientY;wKsv=wS.amt;}
function wMv(e){if(!wKd)return;var ev=e.touches?e.touches[0]:e;wS.amt=wKsv+(wKsy-ev.clientY)*0.5;updW();if(e.cancelable)e.preventDefault();}
function wEn(){wKd=0;}
wKn.addEventListener('mousedown',wSt);wKn.addEventListener('touchstart',wSt,{passive:false});
document.addEventListener('mousemove',wMv);document.addEventListener('touchmove',wMv,{passive:false});
document.addEventListener('mouseup',wEn);document.addEventListener('touchend',wEn);
document.getElementById('w-mono').onclick=function(e){e.stopPropagation();wS.mono=!wS.mono;window.__yexWiderMono=!!wS.mono;this.classList.toggle('on',!!wS.mono);updW();if(typeof C!=='undefined')C.update();};
document.getElementById('w-cls').onclick=function(){eW.classList.remove('on');setWinState('pv-wider',false);};
updW(true);
var qS={ms:0,route:'L+R'};
var qVl=document.getElementById('qh-vl'),qIn=document.getElementById('qh-in');
function applyQH(skipSync){
if(window.__landerHookUIMode==='stealth-ui')return;
if(typeof P!=='undefined'){P.micQuickHaas=Math.round((Number(qS.ms)||0)*100)/100;P._qhRoute=String(qS.route||'L+R');}
if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();
var fx=window.BienNodes&&window.BienNodes.micStereoFX;if(!fx)return;
var ctx=window.DiscordContext;
var setD=function(n,val){if(ctx&&n.delayTime.setTargetAtTime)n.delayTime.setTargetAtTime(val,ctx.currentTime,0.012);else n.delayTime.value=val;};
var v=qS.ms,a=Math.abs(v),dv=a/1000,r=qS.route;
var isMono=window.__yexWiderMono||(typeof P!=='undefined'&&P.outputRouting==='Mono');
if(isMono||a<0.05){fx.qhDryL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetL.gain.value=0;fx.qhWetR.gain.value=0;setD(fx.qhDelayL,0);setD(fx.qhDelayR,0);return;}
if(r==='Mono'){setD(fx.qhDelayL,dv);setD(fx.qhDelayR,dv);fx.qhDryL.gain.value=0;fx.qhDryR.gain.value=0;fx.qhWetL.gain.value=1;fx.qhWetR.gain.value=1;}
else if(r==='Dual L'){setD(fx.qhDelayL,dv);setD(fx.qhDelayR,0);fx.qhDryL.gain.value=0;fx.qhWetL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetR.gain.value=0;}
else if(r==='Dual R'){setD(fx.qhDelayR,dv);setD(fx.qhDelayL,0);fx.qhDryR.gain.value=0;fx.qhWetR.gain.value=1;fx.qhDryL.gain.value=1;fx.qhWetL.gain.value=0;}
else{if(v>0){setD(fx.qhDelayL,dv);setD(fx.qhDelayR,0);fx.qhDryL.gain.value=0;fx.qhWetL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetR.gain.value=0;}else{setD(fx.qhDelayR,dv);setD(fx.qhDelayL,0);fx.qhDryR.gain.value=0;fx.qhWetR.gain.value=1;fx.qhDryL.gain.value=1;fx.qhWetL.gain.value=0;}}
}
function updQ(skipSync){
var v=qS.ms,a=Math.abs(v);
var txt=a<0.05?'0.0ms C':(a<10?'0'+a.toFixed(1):a.toFixed(1))+'ms '+(v>0?'R':'L');
qVl.textContent=txt;
qIn.style.transform='translateX(-50%) rotate('+((v/8)*135)+'deg)';
applyQH(skipSync);
}
var qKd=0,qKsy=0,qKsv=0;var qKn=document.getElementById('qh-kn');
function qSt(e){e.stopPropagation();e.preventDefault();qKd=1;var ev=e.touches?e.touches[0]:e;qKsy=ev.clientY;qKsv=qS.ms;}
function qMv(e){if(!qKd)return;var ev=e.touches?e.touches[0]:e;qS.ms=Math.max(-8,Math.min(8,qKsv+(qKsy-ev.clientY)*0.15));updQ();if(e.cancelable)e.preventDefault();}
function qEn(){qKd=0;}
qKn.addEventListener('mousedown',qSt);qKn.addEventListener('touchstart',qSt,{passive:false});
document.addEventListener('mousemove',qMv);document.addEventListener('touchmove',qMv,{passive:false});
document.addEventListener('mouseup',qEn);document.addEventListener('touchend',qEn);
eQ.querySelectorAll('.rb').forEach(function(b){b.onclick=function(e){e.stopPropagation();eQ.querySelectorAll('.rb').forEach(function(x){x.classList.remove('on');});b.classList.add('on');qS.route=b.getAttribute('data-r');applyQH();};});
document.getElementById('qh-cls').onclick=function(){eQ.classList.remove('on');setWinState('quickhaas',false);};
var firstRB=eQ.querySelector('.rb[data-r="L+R"]');if(firstRB)firstRB.classList.add('on');
var qhHelp=document.getElementById('qh-help');if(qhHelp)qhHelp.onclick=function(){alert('Quick Haas\n\nGira el knob para delay entre canales.');};
updQ(true);
var pS={iL:0,iR:0,sw:0,m:0,cL:1,cCR:0,cR:1,oL:1,oCR:0,oR:1,panLaw:-6,lofi:0,link:1,dirty:0};
function pnpSet(id,on){var el=document.getElementById(id);if(!el)return;if(on){el.classList.remove('off');el.classList.add('on');}else{el.classList.remove('on');el.classList.add('off');}}
function pnpRefresh(){pnpSet('pnp-iL',!!pS.iL);pnpSet('pnp-iR',!!pS.iR);pnpSet('pnp-sw',!!pS.sw);pnpSet('pnp-cL',!!pS.cL);pnpSet('pnp-cLR',!!pS.cCR);pnpSet('pnp-cR',!!pS.cR);pnpSet('pnp-m',!!pS.m);pnpSet('pnp-lofi',!!pS.lofi);pnpSet('pnp-link',!!pS.link);pnpSet('pnp-oL',!!pS.oL);pnpSet('pnp-oLR',!!pS.oCR);pnpSet('pnp-oR',!!pS.oR);pnpSet('pnp-6',pS.panLaw===-6);pnpSet('pnp-3',pS.panLaw===-3);pnpSet('pnp-0',pS.panLaw===0);}
function updPnp(skipSync){if(window.__landerHookUIMode==='stealth-ui')return;if(typeof P!=='undefined'){P._pnpJson=pS.dirty?JSON.stringify(pS):'';}if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();var n=window.PaniNodes;if(!n||!n.router)return;var r=n.router,pl=pS.panLaw===-6?0.5:(pS.panLaw===-3?0.7071:1),inL=!!(pS.cL||pS.cCR),inR=!!(pS.cR||pS.cCR);if(!inL&&!inR){inL=true;inR=true;}var outL=!!(pS.oL||pS.oCR),outR=!!(pS.oR||pS.oCR);if(!outL&&!outR){outL=true;outR=true;}var aL=inL?(pS.iL?-1:1):0,aR=inR?(pS.iR?-1:1):0,mLL=0,mRL=0,mLR=0,mRR=0,forceM=!!(pS.m||window.__yexWiderMono||(typeof P!=='undefined'&&P.outputRouting==='Mono'));if(pS.cCR||forceM){var s1=inL?1:0,s2=inR?1:0,ns=(s1&&s2)?pl:1;mLL=s1*ns;mRL=s2*ns;mLR=s1*ns;mRR=s2*ns;if(pS.iL){mLL=-mLL;mRL=-mRL;}if(pS.iR){mLR=-mLR;mRR=-mRR;}if(pS.sw){var w1=mLL,w2=mRL;mLL=mLR;mRL=mRR;mLR=w1;mRR=w2;}}else{if(inL&&!inR){if(outL&&!outR){mLL=aL;}else if(!outL&&outR){mLR=aL;}else{mLL=aL;mLR=aL;}}else if(!inL&&inR){if(outL&&!outR){mRL=aR;}else if(!outL&&outR){mRR=aR;}else{mRL=aR;mRR=aR;}}else{mLL=aL;mRL=0;mLR=0;mRR=aR;if(pS.sw){var t1=mLL,t2=mRL;mLL=mLR;mRL=mRR;mLR=t1;mRR=t2;}}}if(pS.oCR&&!forceM){if(Math.abs((mLL+mRL)+(mLR+mRR))<0.01){mLL=pl;mRL=pl;mLR=pl;mRR=pl;}else{var sL=(mLL+mLR)*pl,sR=(mRL+mRR)*pl;mLL=sL;mRL=sR;mLR=sL;mRR=sR;}}else if(!pS.oCR){if(!outL){mLL=0;mRL=0;}if(!outR){mLR=0;mRR=0;}}if(Math.abs(mLL+mRL)<0.01&&Math.abs(mLR+mRR)<0.01){mLL=outL?1:0;mRR=outR?1:0;}window.__yexPnpSolo=(Math.abs(mLL)+Math.abs(mRL)<0.01)!==(Math.abs(mLR)+Math.abs(mRR)<0.01);var t0=(typeof C!=='undefined'&&C.engineCtx)?C.engineCtx.currentTime:0,sg=function(gn,v){try{gn.gain.cancelScheduledValues(t0);}catch(_){}gn.gain.value=v;};sg(r.gLL,mLL);sg(r.gRL,mRL);sg(r.gLR,mLR);sg(r.gRR,mRR);if(n.lofiFilter)n.lofiFilter.frequency.value=pS.lofi?2800:20000;if(window.__yexSyncAO)window.__yexSyncAO();}function pnpTog(id,key){var el=document.getElementById(id);if(!el)return;var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);pS[key]=pS[key]?0:1;pS.dirty=1;pnpRefresh();updPnp();}el.addEventListener('click',h);el.addEventListener('touchend',h,{passive:false});}function pnpRad(id,key,val){var el=document.getElementById(id);if(!el)return;var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);pS[key]=val;pS.dirty=1;pnpRefresh();updPnp();}el.addEventListener('click',h);el.addEventListener('touchend',h,{passive:false});}pnpTog('pnp-iL','iL');pnpTog('pnp-iR','iR');pnpTog('pnp-sw','sw');pnpTog('pnp-cL','cL');pnpTog('pnp-cLR','cCR');pnpTog('pnp-cR','cR');pnpTog('pnp-m','m');pnpTog('pnp-lofi','lofi');pnpTog('pnp-link','link');pnpTog('pnp-oL','oL');pnpTog('pnp-oLR','oCR');pnpTog('pnp-oR','oR');pnpRad('pnp-6','panLaw',-6);pnpRad('pnp-3','panLaw',-3);pnpRad('pnp-0','panLaw',0);document.getElementById('pnp-cls').onclick=function(){eP.classList.remove('on');setWinState('pnp',false);};pnpRefresh();var polS={mode:'off'};function updPol(skipSync){if(window.__landerHookUIMode==='stealth-ui')return;var m=polS.mode;if(typeof P!=='undefined'){P._polMode=String(m||'off');}if((m==='l'||m==='r')&&(typeof P!=='undefined'&&P.outputRouting==='Mono')){P.outputRouting='Stereo';var os=document.getElementById('outputRouting');if(os)os.value='Stereo';if(typeof C!=='undefined'&&window.BienNodes&&window.BienNodes.outRouter)C.applyOutputRouting('Stereo',window.BienNodes.outRouter);}if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();var gl=1,gr=1;if(m==='l'){gl=-1;}else if(m==='r'){gr=-1;}else if(m==='lr'){gl=-1;gr=-1;}var pn=window.PaniNodes&&window.PaniNodes.polarityNode;if(pn&&pn.port)pn.port.postMessage({gL:gl,gR:gr});ePol.querySelectorAll('.pbtn').forEach(function(b){var em=b.getAttribute('data-mode');if(em===m)b.classList.add('sel');else b.classList.remove('sel');});ePol.querySelectorAll('.pled').forEach(function(l){var el=l.getAttribute('data-led');if(el===m)l.classList.add('on');else l.classList.remove('on');});}ePol.querySelectorAll('.pbtn').forEach(function(b){var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);polS.mode=b.getAttribute('data-mode');updPol();}b.addEventListener('click',h);b.addEventListener('touchend',h,{passive:false});});document.getElementById('pol-cls').onclick=function(){ePol.classList.remove('on');setWinState('polarity',false);};updPol(true);
window.__yexSyncVstUIFromP=function(){try{if(window.__landerHookUIMode==='stealth-ui'){if(typeof window.__landerRefreshPanUI==='function')window.__landerRefreshPanUI();return;}if(typeof P!=='object'||!P)return;wS.amt=Math.max(0,Math.min(100,Number(P.micWider)||0));wS.mono=P._widerMono?1:0;var wmBtn=document.getElementById('w-mono');if(wmBtn)wmBtn.classList.toggle('on',!!wS.mono);updW(true);qS.ms=Math.max(-8,Math.min(8,Number(P.micQuickHaas)||0));qS.route=String(P._qhRoute||'L+R');eQ.querySelectorAll('.rb').forEach(function(x){x.classList.toggle('on',x.getAttribute('data-r')===qS.route);});updQ(true);if(P._pnpJson){try{var parsed=JSON.parse(P._pnpJson);if(parsed&&typeof parsed==='object'){Object.assign(pS,parsed);}}catch(_){}}else{Object.assign(pS,{iL:0,iR:0,sw:0,m:0,cL:1,cCR:0,cR:1,oL:1,oCR:0,oR:1,panLaw:-6,lofi:0,link:1,dirty:0});}pnpRefresh();polS.mode=String(P._polMode||'off');updPol(true);}catch(_){}};
window.__yexReapply=function(){if(window.__landerHookUIMode==='stealth-ui'){try{if(typeof window.__landerRefreshPanUI==='function')window.__landerRefreshPanUI();}catch(_){}return;}try{updW(true);}catch(e){}try{applyQH(true);}catch(e){}try{if(pS.dirty)updPnp(true);}catch(e){}try{updPol(true);}catch(e){}};
})();
}else{
window.__yexReapply=function(){
  try{
    var ctx=window.DiscordContext||(C&&C.engineCtx);
    window.__yexWiderMono=!!(typeof P!=='undefined'&&P._widerMono&&!P._widerBypass);
    var isMono=!!(window.__yexWiderMono||(typeof P!=='undefined'&&P.outputRouting==='Mono'));
    var fx=window.BienNodes&&window.BienNodes.micStereoFX;
    if(fx){
      /* v10.26 Wider 2.0 crossover is now processed cleanly in panRack */
      fx.wideL.gain.value=0;fx.wideR.gain.value=0;
      if(typeof C==='object'&&C&&C._panRack&&C.engineCtx&&typeof window.__landerApplyPanRack==='function'){try{window.__landerApplyPanRack(C._panRack,C.engineCtx);}catch(_){}}
      var qv=Number(P.micQuickHaas||0),qa=Math.abs(qv),qdv=Math.min(0.05,qa/1000),qr=String(P._qhRoute||'L+R');
      var setD=function(n,val){if(ctx&&n.delayTime.setTargetAtTime)n.delayTime.setTargetAtTime(val,ctx.currentTime,0.012);else n.delayTime.value=val;};
      if(isMono||qa<0.05){fx.qhDryL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetL.gain.value=0;fx.qhWetR.gain.value=0;setD(fx.qhDelayL,0);setD(fx.qhDelayR,0);}
      else if(qr==='Mono'){setD(fx.qhDelayL,qdv);setD(fx.qhDelayR,qdv);fx.qhDryL.gain.value=0;fx.qhDryR.gain.value=0;fx.qhWetL.gain.value=1;fx.qhWetR.gain.value=1;}
      else if(qr==='Dual L'){setD(fx.qhDelayL,qdv);setD(fx.qhDelayR,0);fx.qhDryL.gain.value=0;fx.qhWetL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetR.gain.value=0;}
      else if(qr==='Dual R'){setD(fx.qhDelayR,qdv);setD(fx.qhDelayL,0);fx.qhDryR.gain.value=0;fx.qhWetR.gain.value=1;fx.qhDryL.gain.value=1;fx.qhWetL.gain.value=0;}
      else if(qv>0){setD(fx.qhDelayL,qdv);setD(fx.qhDelayR,0);fx.qhDryL.gain.value=0;fx.qhWetL.gain.value=1;fx.qhDryR.gain.value=1;fx.qhWetR.gain.value=0;}
      else{setD(fx.qhDelayR,qdv);setD(fx.qhDelayL,0);fx.qhDryR.gain.value=0;fx.qhWetR.gain.value=1;fx.qhDryL.gain.value=1;fx.qhWetL.gain.value=0;}
    }
    var pn=window.PaniNodes;
    if(pn){
      if(pn.router){
        var r=pn.router,t0=ctx?ctx.currentTime:0,sg=function(gn,v){try{gn.gain.cancelScheduledValues(t0);}catch(_){}gn.gain.value=v;};
        var pObj=null;
        if(P._pnpJson){try{pObj=JSON.parse(P._pnpJson);}catch(_){pObj=null;}}
        if(pObj&&pObj.dirty){
          var pl=pObj.panLaw===-6?0.5:(pObj.panLaw===-3?0.7071:1),inL=!!(pObj.cL||pObj.cCR),inR=!!(pObj.cR||pObj.cCR);
          if(!inL&&!inR){inL=true;inR=true;}
          var outL=!!(pObj.oL||pObj.oCR),outR=!!(pObj.oR||pObj.oCR);
          if(!outL&&!outR){outL=true;outR=true;}
          var aL=inL?(pObj.iL?-1:1):0,aR=inR?(pObj.iR?-1:1):0,mLL=0,mRL=0,mLR=0,mRR=0,forceM=!!(pObj.m||isMono);
          if(pObj.cCR||forceM){var s1=inL?1:0,s2=inR?1:0,ns=(s1&&s2)?pl:1;mLL=s1*ns;mRL=s2*ns;mLR=s1*ns;mRR=s2*ns;if(pObj.iL){mLL=-mLL;mRL=-mRL;}if(pObj.iR){mLR=-mLR;mRR=-mRR;}if(pObj.sw){var w1=mLL,w2=mRL;mLL=mLR;mRL=mRR;mLR=w1;mRR=w2;}}
          else if(inL&&!inR){if(outL&&!outR){mLL=aL;}else if(!outL&&outR){mLR=aL;}else{mLL=aL;mLR=aL;}}
          else if(!inL&&inR){if(outL&&!outR){mRL=aR;}else if(!outL&&outR){mRR=aR;}else{mRL=aR;mRR=aR;}}
          else{mLL=aL;mRL=0;mLR=0;mRR=aR;if(pObj.sw){var t1=mLL,t2=mRL;mLL=mLR;mRL=mRR;mLR=t1;mRR=t2;}}
          if(pObj.oCR&&!forceM){if(Math.abs((mLL+mRL)+(mLR+mRR))<0.01){mLL=pl;mRL=pl;mLR=pl;mRR=pl;}else{var sL=(mLL+mLR)*pl,sR=(mRL+mRR)*pl;mLL=sL;mRL=sR;mLR=sL;mRR=sR;}}
          else if(!pObj.oCR){if(!outL){mLL=0;mRL=0;}if(!outR){mLR=0;mRR=0;}}
          if(Math.abs(mLL+mRL)<0.01&&Math.abs(mLR+mRR)<0.01){mLL=outL?1:0;mRR=outR?1:0;}
          window.__yexPnpSolo=(Math.abs(mLL)+Math.abs(mRL)<0.01)!==(Math.abs(mLR)+Math.abs(mRR)<0.01);
          sg(r.gLL,mLL);sg(r.gRL,mRL);sg(r.gLR,mLR);sg(r.gRR,mRR);
          if(pn.lofiFilter)pn.lofiFilter.frequency.value=pObj.lofi?2800:20000;
        }else{
          window.__yexPnpSolo=false;
          sg(r.gLL,1);sg(r.gRL,0);sg(r.gLR,0);sg(r.gRR,1);
          if(pn.lofiFilter)pn.lofiFilter.frequency.value=20000;
        }
      }
      if(pn.polarityNode&&pn.polarityNode.port){
        var pm=String(P._polMode||'off');
        var gl=1,gr=1;if(pm==='l'){gl=-1;}else if(pm==='r'){gr=-1;}else if(pm==='lr'){gl=-1;gr=-1;}
        pn.polarityNode.port.postMessage({gL:gl,gR:gr});
      }
    }
  }catch(_){}
};
}
(function(){
var unlocked=false;
function unlock(){
if(unlocked)return;unlocked=true;
try{
[C._mp3Audio,C._mp3Audio2].forEach(function(a){
if(!a||!a.src)return;
var sv=a.volume;a.volume=0;
var pr=a.play();
if(pr&&pr.then){pr.then(function(){a.pause();a.currentTime=0;a.volume=sv;a._unlocked=true;}).catch(function(){a.volume=sv;});}
else{a._unlocked=true;a.volume=sv;}
});
if(C.engineCtx&&C.engineCtx.state!=='running')C.engineCtx.resume().catch(function(){});
}catch(e){}
}
document.addEventListener('click',unlock,true);
document.addEventListener('touchstart',unlock,true);
document.addEventListener('keydown',unlock,true);
})();
window.YEX_DIAGNOSTICS=function(){return C.diagnostics();};
window.YEX_FORCE_STEREO=function(){C.applyIOSFix();return C.diagnostics();};





/*__YEX_CONFI_S__*/try{(function __yexConfiMod(){if(window.__yexConfiInit||window.__landerHookEngineOnly)return;window.__yexConfiInit=true;var PLATS={VR:{lbl:'VR',name:'Meta Quest',sub:'Discord VR',os:'Android',browser:'Discord VR',device:'Meta Quest',slot:'vr'},PS:{lbl:'PS',name:'PlayStation',sub:'Consola',os:'Playstation',browser:'Discord Embedded',device:'PlayStation',slot:'embedded'},XBOX:{lbl:'XBOX',name:'Xbox',sub:'Consola',os:'Xbox',browser:'Discord Embedded',device:'Xbox',slot:'embedded'},IOS:{lbl:'iOS',name:'iPhone',sub:'Discord iOS',os:'iOS',browser:'Discord iOS',device:'iPhone',slot:'mobile'},ANDROID:{lbl:'AND',name:'Android',sub:'Discord Mobile',os:'Android',browser:'Discord Android',device:'Discord Android',slot:'mobile'},DESKTOP:{lbl:'PC',name:'Windows',sub:'Discord Client',os:'Windows',browser:'Discord Client',device:'',slot:'desktop'},WEB:{lbl:'WEB',name:'Chrome',sub:'Navegador',os:'Linux',browser:'Chrome',device:'',slot:'web'}};var PKEYS=['VR','PS','XBOX','IOS','ANDROID','DESKTOP','WEB'];var PI_COLS={online:'rgb(35,165,90)',idle:'rgb(240,178,50)',dnd:'rgb(242,63,67)',streaming:'rgb(89,54,149)',invisible:'rgb(128,132,142)'};var PI_LBL={desktop:'PC',web:'Web',mobile:'Movil',embedded:'Consola',vr:'VR'};var PI_ORD=['web','vr','embedded','desktop','mobile'];var CFG={plats:[],piOn:true,showProf:true,showChat:true,showList:true,showSelf:true,autoApply:false,iconSz:16};try{var sv=JSON.parse(localStorage.getItem('yex_confi_v1')||'{}');if(sv&&typeof sv==='object')CFG=Object.assign(CFG,sv);if(!Array.isArray(CFG.plats))CFG.plats=[];CFG.plats=CFG.plats.filter(function(k){return !!PLATS[k];});}catch(_){}var saveCfg=function(){try{localStorage.setItem('yex_confi_v1',JSON.stringify(CFG));}catch(_){}};window.__yexSpoofPlat=CFG.plats.length?CFG.plats[0]:'OFF';window.__yexSpoofForceId=false;window.__yexSpoofPending=false;var _sock=null,_pStore=null,_uStore=null,_sStore=null,pktCnt=0,capToken=window.__yexCapTok||'',capStatus=window.__yexCapSt||'online',lastMainPlat=window.__yexLastMain||'';var liveCS={},liveNames={},liveMyId='',liveMyName='',liveMyGlobal='',liveMySess={};var cPane=null,cTab=null,stEl=null,gwBadge=null,dotEl=null,sessEl=null,prevEl=null,statS=null,statO=null,statP=null,piTimer=null;function isGW(u){return typeof u==='string'&&u.indexOf('gateway')!==-1&&u.indexOf('discord')!==-1;}function piSvg(plat,st,sz){var c=st?(PI_COLS[st]||'rgb(35,165,90)'):'currentColor',t=(PI_LBL[plat]||plat)+(st?' ('+st+')':''),s=sz||16,p='';if(plat==='web')p='<path fill="currentColor" d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2Zm-1 17.93c-3.95-.49-7-3.85-7-7.93 0-.62.08-1.21.21-1.79L9 15v1c0 1.1.9 2 2 2v1.93Zm6.9-2.54c-.26-.81-1-1.39-1.9-1.39h-1v-3c0-.55-.45-1-1-1H8v-2h2c.55 0 1-.45 1-1V7h2c1.1 0 2-.9 2-2v-.41c2.93 1.19 5 4.06 5 7.41 0 2.08-.8 3.97-2.1 5.39Z"/>';else if(plat==='vr')p='<path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M5.5 6C3.57 6 2 7.57 2 9.5V10h-.5c-.28 0-.5.22-.5.5v3c0 .28.22.5.5.5H2v.5C2 16.43 3.57 18 5.5 18h2.65c.86 0 1.66-.46 2.1-1.2l.95-1.6c.35-.6 1.25-.6 1.6 0l.95 1.6c.44.74 1.24 1.2 2.1 1.2h2.65c1.93 0 3.5-1.57 3.5-3.5V14h.5c.28 0 .5-.22.5-.5v-3c0-.28-.22-.5-.5-.5H22v-.5C22 7.57 20.43 6 18.5 6h-13Zm0 2.2h13c.72 0 1.3.58 1.3 1.3v5c0 .72-.58 1.3-1.3 1.3h-2.5c-.15 0-.29-.08-.37-.21l-.96-1.62c-1.15-1.94-4.19-1.94-5.34 0l-.96 1.62c-.08.13-.22.21-.37.21H5.5c-.72 0-1.3-.58-1.3-1.3v-5c0-.72.58-1.3 1.3-1.3Z"/>';else if(plat==='mobile')p='<path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M8 2a2.2 2.2 0 0 0-2.2 2.2v15.6A2.2 2.2 0 0 0 8 22h8a2.2 2.2 0 0 0 2.2-2.2V4.2A2.2 2.2 0 0 0 16 2H8Zm-.2 2.8c0-.33.27-.6.6-.6h7.2c.33 0 .6.27.6.6v11.4c0 .33-.27.6-.6.6H8.4a.6.6 0 0 1-.6-.6V4.8Zm4.2 15.1a1.1 1.1 0 1 0 0-2.2 1.1 1.1 0 0 0 0 2.2Z"/>';else if(plat==='desktop')p='<path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M4 3a2 2 0 0 0-2 2v10a2 2 0 0 0 2 2h6v2H7.5a1 1 0 1 0 0 2h9a1 1 0 1 0 0-2H14v-2h6a2 2 0 0 0 2-2V5a2 2 0 0 0-2-2H4Zm0 2h16v10H4V5Z"/>';else if(plat==='embedded')p='<path fill="currentColor" fill-rule="evenodd" clip-rule="evenodd" d="M3.06 20.4q-1.53 0-2.37-1.06T.06 16.74l1.26-9q.27-1.8 1.6-2.97T6.06 3.6h11.88q1.8 0 3.14 1.17t1.6 2.97l1.26 9q.21 1.53-.63 2.6t-2.37 1.06q-.63 0-1.17-.22t-.99-.68l-2.7-2.7H7.92l-2.7 2.7q-.45.45-.99.68t-1.17.22ZM8.5 12h1.25v-1.25H11V9.5H9.75V8.25H8.5V9.5H7.25v1.25H8.5V12Zm7.25-1.5a1 1 0 1 0 0-2 1 1 0 0 0 0 2Zm2 2a1 1 0 1 0 0-2 1 1 0 0 0 0 2Z"/>';else p='<circle cx="12" cy="12" r="6" fill="currentColor"/>';return '<svg title="'+t+'" width="'+s+'" height="'+s+'" viewBox="0 0 24 24" style="color:'+c+';display:block;flex-shrink:0">'+p+'</svg>';}function closeShadows(){var sh=window.__yexShadows||{};Object.keys(sh).forEach(function(k){var s=sh[k];if(!s)return;s.dead=true;if(s.hb)clearInterval(s.hb);if(s.rt)clearTimeout(s.rt);try{if(s.ws&&s.ws.readyState<2)s.ws.close(1000);}catch(_){}});window.__yexShadows={};}function setSt(t,c,dotC){if(stEl){stEl.textContent=t;if(c){stEl.style.color=c;stEl.style.borderColor=c;}}if(dotEl&&dotC)dotEl.style.background=dotC;}function regName(nm,uid){if(!nm||!uid)return;var k=String(nm).trim().toLowerCase();if(k&&k.length<40)liveNames[k]=String(uid);}function regUser(u){if(!u||!u.id)return;var id=String(u.id);if(u.username)regName(u.username,id);if(u.global_name)regName(u.global_name,id);if(u.globalName)regName(u.globalName,id);}function getWs(o){if(!o||typeof o!=='object')return null;try{if(o.webSocket&&typeof o.webSocket.close==='function')return o.webSocket;if(o._webSocket&&typeof o._webSocket.close==='function')return o._webSocket;if(o.socket&&typeof o.socket.close==='function')return o.socket;var ks=Object.keys(o);for(var i=0;i<ks.length;i++){var v=o[ks[i]];if(v&&typeof v.close==='function'&&typeof v.send==='function'&&isGW(v.url))return v;}}catch(_){}return null;}function regStore(v){if(!v||(typeof v!=='object'&&typeof v!=='function'))return;try{var nm=typeof v.getName==='function'?String(v.getName()||''):'';if(!_sock&&(nm==='GatewayConnectionStore'||typeof v.getSocket==='function')){var s0=typeof v.getSocket==='function'?v.getSocket():null;if(s0&&(getWs(s0)||typeof s0.connect==='function'||'sessionId' in s0))_sock=s0;}if(!_pStore&&(nm==='PresenceStore'||(typeof v.getStatus==='function'&&(typeof v.isMobileOnline==='function'||typeof v.getClientStatus==='function'))))_pStore=v;if(!_uStore&&(nm==='UserStore'||(typeof v.getCurrentUser==='function'&&typeof v.getUser==='function')))_uStore=v;if(!_sStore&&(nm==='SessionsStore'||(typeof v.getSessions==='function'&&typeof v.getSession==='function')))_sStore=v;}catch(_){}}function scanWp(){try{var wks=Object.getOwnPropertyNames(window).filter(function(k){return k.indexOf('webpackChunk')===0&&window[k]&&typeof window[k].push==='function';});for(var w=0;w<wks.length;w++){var ch=window[wks[w]],rq=null,id=Math.floor(Math.random()*7e8)+1e8;try{ch.push([[id],{},function(r){rq=r;}]);ch.pop();}catch(_){}var cache=rq&&rq.c;if(!cache||typeof cache!=='object')continue;var ks=Object.keys(cache),didAll=false;for(var i=0;i<ks.length;i++){var m=cache[ks[i]],ex=m&&m.exports;if(!ex||(typeof ex!=='object'&&typeof ex!=='function'))continue;regStore(ex);var ek=[];try{ek=Object.getOwnPropertyNames(ex);}catch(_){}for(var j=0;j<ek.length;j++){var k=ek[j];if(k==='length'||k==='name'||k==='prototype'||k==='caller'||k==='arguments'||k==='__esModule')continue;var v;try{v=ex[k];}catch(_){continue;}if(!v||(typeof v!=='object'&&typeof v!=='function'))continue;if(!didAll&&typeof v.getAll==='function'){try{var all=v.getAll();if(Array.isArray(all)&&all.length>20&&all[0]&&typeof all[0].getName==='function'){didAll=true;for(var a=0;a<all.length;a++)regStore(all[a]);}}catch(_){}}regStore(v);}if(_sock&&_pStore&&_uStore&&_sStore)return;}}}catch(_){}}function normClient(ci){if(!ci)return '';var c=String(ci.client||'').toLowerCase();if(c==='vr'||c==='embedded'||c==='desktop'||c==='web'||c==='mobile')return c;var os=String(ci.os||'').toLowerCase();if(os.indexOf('quest')!==-1||c.indexOf('vr')!==-1)return 'vr';if(os.indexOf('playstation')!==-1||os.indexOf('xbox')!==-1||c.indexOf('embed')!==-1)return 'embedded';if(os==='ios'||os==='android'||c.indexOf('mobile')!==-1)return 'mobile';if(c&&c!=='unknown')return c;if(os==='windows'||os==='macos'||os==='linux')return 'desktop';return '';}function parseSessions(arr){if(!Array.isArray(arr))return;var mp={};for(var i=0;i<arr.length;i++){var s=arr[i];if(!s||s.status==='offline')continue;var cl=normClient(s.client_info||s.clientInfo);if(cl)mp[cl]=s.status||'online';}liveMySess=mp;var mid=getMyId();if(mid&&Object.keys(mp).length)liveCS[mid]=Object.assign({},mp);}function savePres(p){if(!p||typeof p!=='object')return;if(p.user)regUser(p.user);var uid=p.user_id||(p.user&&p.user.id);if(!uid)return;uid=String(uid);if(p.status==='offline'){delete liveCS[uid];return;}var cs=p.client_status||p.clientStatus;if(cs&&typeof cs==='object'&&Object.keys(cs).length){liveCS[uid]=Object.assign({},cs);}}function handlePkt(pkt){if(!pkt||typeof pkt!=='object')return;var t=pkt.t,d=pkt.d;if(!t||!d)return;pktCnt++;if(t==='READY'){if(d.user){regUser(d.user);if(d.user.id)liveMyId=String(d.user.id);if(d.user.username)liveMyName=String(d.user.username);if(d.user.global_name)liveMyGlobal=String(d.user.global_name);}if(Array.isArray(d.users))d.users.forEach(regUser);if(d.sessions)parseSessions(d.sessions);if(d.merged_presences){if(Array.isArray(d.merged_presences.friends))d.merged_presences.friends.forEach(savePres);if(Array.isArray(d.merged_presences.guilds))d.merged_presences.guilds.forEach(function(g){if(Array.isArray(g))g.forEach(savePres);});}if(Array.isArray(d.presences))d.presences.forEach(savePres);if(Array.isArray(d.guilds))d.guilds.forEach(function(g){if(g&&Array.isArray(g.presences))g.presences.forEach(savePres);});updUI();scanPI();}else if(t==='READY_SUPPLEMENTAL'){if(d.merged_presences){if(Array.isArray(d.merged_presences.friends))d.merged_presences.friends.forEach(savePres);if(Array.isArray(d.merged_presences.guilds))d.merged_presences.guilds.forEach(function(g){if(Array.isArray(g))g.forEach(savePres);});}if(Array.isArray(d.guilds))d.guilds.forEach(function(g){if(g&&Array.isArray(g.presences))g.presences.forEach(savePres);});updUI();scanPI();}else if(t==='SESSIONS_REPLACE'){parseSessions(d);updUI();scanPI();}else if(t==='PRESENCE_UPDATE'){savePres(d);}else if(t==='GUILD_MEMBERS_CHUNK'){if(Array.isArray(d.members))d.members.forEach(function(m){if(m&&m.user){regUser(m.user);if(m.nick)regName(m.nick,m.user.id);}});if(Array.isArray(d.presences))d.presences.forEach(savePres);}else if(t==='GUILD_MEMBER_LIST_UPDATE'&&Array.isArray(d.ops)){d.ops.forEach(function(op){var its=op.items||(op.item?[op.item]:[]);its.forEach(function(it){if(it&&it.member&&it.member.user){regUser(it.member.user);if(it.member.nick)regName(it.member.nick,it.member.user.id);if(it.member.presence)savePres({user_id:it.member.user.id,status:it.member.presence.status,client_status:it.member.presence.client_status});}});});}}function attachZlib(ws){if(!ws||ws.__yexZC||ws.__yexShadow)return;ws.__yexZC=true;if((ws.url||'').indexOf('zlib-stream')===-1||typeof DecompressionStream!=='function')return;var wr=null;try{var ds=new DecompressionStream('deflate');wr=ds.writable.getWriter();var rd=ds.readable.getReader(),dec=new TextDecoder(),acc='';(function pump(){rd.read().then(function(res){if(res.done)return;if(res.value){acc+=dec.decode(res.value,{stream:true});if(acc.length>2000000){acc='';}else if(acc.charAt(acc.length-1)==='}'){try{var obj=(window.__yexOrigJP||JSON.parse)(acc);acc='';handlePkt(obj);}catch(_){}}}pump();}).catch(function(){wr=null;});})();}catch(_){wr=null;}ws.addEventListener('message',function(ev){if(window.__yex_killed||!wr)return;var d=window.__yexOrigMsgC&&window.__yexOrigMsgC.get?window.__yexOrigMsgC.get.call(ev):ev.data;if(d instanceof ArrayBuffer){try{wr.write(new Uint8Array(d)).catch(function(){wr=null;});}catch(_){wr=null;}}else if(d&&typeof d.arrayBuffer==='function'){d.arrayBuffer().then(function(ab){if(wr)wr.write(new Uint8Array(ab)).catch(function(){wr=null;});}).catch(function(){});}});ws.addEventListener('close',function(){if(wr){try{wr.close().catch(function(){});}catch(_){}wr=null;}});}function updStBar(){if(!CFG.plats.length){setSt('MODO REAL: Sin Spoofer activo','rgb(148,163,184)','rgb(148,163,184)');return;}var sh=window.__yexShadows||{},liveSh=0;Object.keys(sh).forEach(function(k){if(sh[k]&&sh[k].ws&&sh[k].ws.readyState===1)liveSh++;});var lbls=CFG.plats.map(function(k){return PLATS[k].lbl;}).join(' + ');setSt('ACTIVO: '+lbls+(CFG.plats.length>1?' ('+(liveSh+1)+'/'+CFG.plats.length+')':' (IDENTIFY OK)'),'rgb(52,211,153)','rgb(35,165,90)');}function spawnShadow(pk,delayMs){if(!capToken||!PLATS[pk])return;var sh=window.__yexShadows=window.__yexShadows||{};if(sh[pk]&&sh[pk].ws&&sh[pk].ws.readyState<2)return;var entry={dead:false,ws:null,hb:null,rt:null,seq:null,tries:0};sh[pk]=entry;var open=function(){if(entry.dead||window.__yex_killed)return;var RawWS=window.__yexRawWS||window.WebSocket,oSend=window.__yexOrigWSSend||window.__yexRawSend||RawWS.prototype.send,oJP=window.__yexOrigJP||JSON.parse,w;try{w=new RawWS('wss://gateway.discord.gg/?v=9&encoding=json');}catch(_){return;}w.__yexShadow=true;entry.ws=w;w.onmessage=function(ev){if(entry.dead)return;try{var d=window.__yexOrigMsgC&&window.__yexOrigMsgC.get?window.__yexOrigMsgC.get.call(ev):ev.data;if(typeof d!=='string')return;var m=oJP(d);if(m.s!=null)entry.seq=m.s;if(m.op===10&&m.d&&m.d.heartbeat_interval){var iv=Math.max(15000,m.d.heartbeat_interval);if(entry.hb)clearInterval(entry.hb);entry.hb=setInterval(function(){if(entry.dead||w.readyState!==1)return;try{oSend.call(w,JSON.stringify({op:1,d:entry.seq}));}catch(_){}},iv);var pr=PLATS[pk];oSend.call(w,JSON.stringify({op:2,d:{token:capToken,capabilities:16381,properties:{os:pr.os,browser:pr.browser,device:pr.device},presence:{status:capStatus||'online',since:0,activities:[],afk:false},compress:false}}));}else if(m.op===1){try{oSend.call(w,JSON.stringify({op:1,d:entry.seq}));}catch(_){}}else if(m.op===0&&m.t==='READY'){entry.tries=0;updStBar();updUI();setTimeout(scanPI,500);}}catch(_){}};w.onclose=function(ce){if(entry.hb){clearInterval(entry.hb);entry.hb=null;}if(entry.dead||window.__yex_killed)return;if(ce&&(ce.code===4004||ce.code===4010||ce.code===4011||ce.code===4014))return;if(entry.tries<3){entry.tries++;entry.rt=setTimeout(open,4000);}};};entry.rt=setTimeout(open,delayMs||0);}function syncShadows(){var want={};for(var i=1;i<CFG.plats.length;i++)want[CFG.plats[i]]=true;var sh=window.__yexShadows=window.__yexShadows||{};Object.keys(sh).forEach(function(k){if(!want[k]){sh[k].dead=true;if(sh[k].hb)clearInterval(sh[k].hb);if(sh[k].rt)clearTimeout(sh[k].rt);try{if(sh[k].ws&&sh[k].ws.readyState<2)sh[k].ws.close(1000);}catch(_){}delete sh[k];}});if(!capToken)return;var dly=300;for(var j=1;j<CFG.plats.length;j++){var pk=CFG.plats[j];if(!sh[pk]||!sh[pk].ws||sh[pk].ws.readyState>1){spawnShadow(pk,dly);dly+=800;}}updStBar();updUI();}function pushStatusShadows(st){var sh=window.__yexShadows||{},oSend=window.__yexOrigWSSend||window.__yexRawSend||WebSocket.prototype.send;Object.keys(sh).forEach(function(k){var s=sh[k];if(s&&s.ws&&s.ws.readyState===1){try{oSend.call(s.ws,JSON.stringify({op:3,d:{since:0,activities:[],status:st,afk:false}}));}catch(_){}}});}function patchId(j){var pr=PLATS[window.__yexSpoofPlat];if(!pr||!j||!j.d)return false;var p=j.d.properties;if(!p||typeof p!=='object')return false;if('$browser' in p||'$os' in p){p.$os=pr.os;p.$browser=pr.browser;p.$device=pr.device;}p.os=pr.os;p.browser=pr.browser;p.device=pr.device;return true;}function doReconn(){window.__yexSpoofForceId=true;window.__yexSpoofPending=false;if(!_sock)scanWp();if(_sock){try{_sock.sessionId=null;_sock.seq=0;if('resumeGatewayUrl' in _sock)_sock.resumeGatewayUrl=null;if(_sock.backoff){try{_sock.backoff.fails=0;_sock.backoff.current=50;if(typeof _sock.backoff.cancel==='function')_sock.backoff.cancel();}catch(_){}}var w0=getWs(_sock);if(w0&&w0.readyState<2){setSt('Reconectando Gateway...','rgb(96,165,250)','rgb(96,165,250)');w0.close(4000);return;}}catch(_){}}var ws=window.__yexGatewayWS;if(ws&&ws.readyState===1&&isGW(ws.url)){setSt('Forzando IDENTIFY...','rgb(96,165,250)','rgb(96,165,250)');try{ws.close(4000);return;}catch(_){}}window.__yexSpoofPending=true;setSt('Capturando Gateway...','rgb(251,191,36)','rgb(251,191,36)');try{window.dispatchEvent(new Event('offline'));setTimeout(function(){try{window.dispatchEvent(new Event('online'));}catch(_){}},90);}catch(_){}}function applyPlats(){saveCfg();window.__yexSpoofPlat=CFG.plats.length?CFG.plats[0]:'OFF';if(!CFG.plats.length){closeShadows();lastMainPlat='OFF';window.__yexLastMain='OFF';doReconn();return;}if(capToken&&lastMainPlat===CFG.plats[0]){setSt('Sincronizando multi-plataforma...','rgb(96,165,250)','rgb(96,165,250)');syncShadows();return;}syncShadows();doReconn();}window.__yexConfiPkt=handlePkt;window.__yexConfiNewWS=function(ws,u){if(ws.__yexShadow)return;if(isGW(u)){window.__yexGatewayWS=ws;attachZlib(ws);}};window.__yexConfiOnEv=function(ev,v){try{var t=ev.target;if(t&&t.__yexShadow)return;if(t&&typeof t.close==='function'&&isGW(t.url)){if(t.readyState===1)window.__yexGatewayWS=t;if(window.__yexSpoofPending&&t.readyState===1){window.__yexSpoofPending=false;window.__yexSpoofForceId=true;setSt('Gateway capturado, reconectando...','rgb(96,165,250)','rgb(96,165,250)');setTimeout(function(){try{t.close(4000);}catch(_){}},30);}}if(v&&typeof v==='object'&&typeof v.t==='string'&&v.d){handlePkt(v);}else if(typeof v==='string'&&v.charAt(0)==='{'&&t&&isGW(t.url)){try{handlePkt((window.__yexOrigJP||JSON.parse)(v));}catch(_){}}}catch(_){}};window.__yexConfiSend=function(ws,data){if(ws&&ws.__yexShadow)return data;try{if(isGW(ws.url)){window.__yexGatewayWS=ws;if(typeof data==='string'&&data.charAt(0)==='{'){var j=(window.__yexOrigJP||JSON.parse)(data);if(j&&j.op===2){window.__yexSpoofForceId=false;window.__yexSpoofPending=false;if(j.d&&typeof j.d.token==='string'&&j.d.token.length>20){capToken=j.d.token;window.__yexCapTok=capToken;}if(j.d&&j.d.presence&&j.d.presence.status){capStatus=j.d.presence.status;window.__yexCapSt=capStatus;}if(patchId(j)){data=JSON.stringify(j);lastMainPlat=window.__yexSpoofPlat;window.__yexLastMain=lastMainPlat;updStBar();setTimeout(syncShadows,320);}else{lastMainPlat='OFF';window.__yexLastMain='OFF';setSt('MODO REAL: Sin Spoofer activo','rgb(148,163,184)','rgb(148,163,184)');}setTimeout(function(){updUI();scanPI();},1000);}else if(j&&j.op===3&&j.d&&j.d.status){capStatus=j.d.status;window.__yexCapSt=capStatus;pushStatusShadows(capStatus);}else if(j&&j.op===6&&window.__yexSpoofForceId){window.__yexSpoofForceId=false;if(j.d){j.d.session_id='0';j.d.seq=0;data=JSON.stringify(j);}setSt('Reiniciando sesion...','rgb(96,165,250)','rgb(96,165,250)');}else if(window.__yexSpoofPending){window.__yexSpoofPending=false;window.__yexSpoofForceId=true;setSt('Gateway capturado, reconectando...','rgb(96,165,250)','rgb(96,165,250)');setTimeout(function(){try{ws.close(4000);}catch(_){}},30);}}}}catch(_){}return data;};if(!window.__yexConfiHooked){window.__yexConfiHooked=true;var origJP=window.__yexOrigJP||JSON.parse;window.__yexOrigJP=origJP;JSON.parse=function(s,rev){var r=origJP.apply(this,arguments);if(!window.__yex_killed&&window.__yexConfiPkt&&r&&typeof r==='object'&&r.op===0&&typeof r.t==='string'&&r.d){try{window.__yexConfiPkt(r);}catch(_){}}return r;};if(window.WebSocket){var RawWS=window.__yexRawWS||window.WebSocket;window.__yexRawWS=RawWS;var prevS=RawWS.prototype.send;window.__yexRawSend=window.__yexRawSend||prevS;RawWS.prototype.send=function(data){if(!window.__yex_killed&&window.__yexConfiSend)data=window.__yexConfiSend(this,data);return prevS.call(this,data);};try{var WPx=new Proxy(RawWS,{construct:function(target,args,newTarget){var ws=Reflect.construct(target,args,newTarget===WPx?target:newTarget);if(!window.__yex_killed&&window.__yexConfiNewWS)window.__yexConfiNewWS(ws,args[0]);return ws;}});window.WebSocket=WPx;}catch(_){}}var mDesc=Object.getOwnPropertyDescriptor(MessageEvent.prototype,'data');if(mDesc&&mDesc.get&&mDesc.configurable){window.__yexOrigMsgC=mDesc;Object.defineProperty(MessageEvent.prototype,'data',{configurable:true,get:function(){var v=mDesc.get.call(this);if(!window.__yex_killed&&window.__yexConfiOnEv)window.__yexConfiOnEv(this,v);return v;}});}}function getMyId(){if(liveMyId)return liveMyId;try{var u=_uStore&&_uStore.getCurrentUser&&_uStore.getCurrentUser();if(u&&u.id){regUser(u);liveMyId=String(u.id);if(u.username)liveMyName=String(u.username);if(u.globalName||u.global_name)liveMyGlobal=String(u.globalName||u.global_name);return liveMyId;}}catch(_){}try{var pi=document.querySelector('[class*="panels_"] img[src*="/avatars/"],[class*="panels_"] img[src*="/users/"]');if(pi){var mm=(pi.getAttribute('src')||'').match(/(?:\/avatars|\/users)\/(\d{17,20})\//);if(mm){liveMyId=mm[1];return liveMyId;}}}catch(_){}return '';}function getMySessMap(){var map=Object.assign({},liveMySess);try{var ss=_sStore&&_sStore.getSessions&&_sStore.getSessions();if(ss&&typeof ss==='object'){Object.keys(ss).forEach(function(k){var s=ss[k];if(!s||s.status==='offline')return;var cl=normClient(s.clientInfo||s.client_info);if(cl)map[cl]=s.status||'online';});}}catch(_){}if(!Object.keys(map).length&&CFG.plats.length){CFG.plats.forEach(function(k){if(PLATS[k])map[PLATS[k].slot]=capStatus||'online';});}return map;}function getCS(uid){if(!uid)return null;var res=liveCS[uid]?Object.assign({},liveCS[uid]):null;try{if(_pStore){if(typeof _pStore.getClientStatus==='function'){var r0=_pStore.getClientStatus(uid);if(r0&&typeof r0==='object')res=Object.assign({},res||{},r0);}var st=_pStore.getState&&_pStore.getState();if(st&&st.clientStatuses&&st.clientStatuses[uid])res=Object.assign({},res||{},st.clientStatuses[uid]);}}catch(_){}var mid=getMyId();if(mid&&uid===mid){var sm=getMySessMap();if(Object.keys(sm).length)res=Object.assign({},res||{},sm);}return res&&Object.keys(res).length?res:null;}function orderedKeys(cs){var keys=[];if(!cs)return keys;PI_ORD.forEach(function(k){if(cs[k]&&cs[k]!=='offline')keys.push(k);});Object.keys(cs).forEach(function(k){if(PI_ORD.indexOf(k)===-1&&cs[k]&&cs[k]!=='offline')keys.push(k);});return keys;}function getFiber(el){if(!el)return null;var ks=Object.keys(el);for(var i=0;i<ks.length;i++){if(ks[i].indexOf('__reactFiber')===0||ks[i].indexOf('__reactInternalInstance')===0)return el[ks[i]];}return null;}function uidFromFiber(el){if(!el)return '';var f=getFiber(el),n=0;while(f&&n<44){var p=f.memoizedProps||f.pendingProps;if(p){if(p.user&&p.user.id)return String(p.user.id);if(p.targetUser&&p.targetUser.id)return String(p.targetUser.id);if(p.author&&p.author.id)return String(p.author.id);if(p.message&&p.message.author&&p.message.author.id)return String(p.message.author.id);if(p.displayProfile&&p.displayProfile.userId)return String(p.displayProfile.userId);if(p.userProfile&&p.userProfile.userId)return String(p.userProfile.userId);if(p.profile&&p.profile.userId)return String(p.profile.userId);if(typeof p.profileUserId==='string'&&/^\d{17,20}$/.test(p.profileUserId))return p.profileUserId;if(typeof p.userId==='string'&&/^\d{17,20}$/.test(p.userId))return p.userId;if(p.member&&p.member.userId)return String(p.member.userId);if(p.member&&p.member.user&&p.member.user.id)return String(p.member.user.id);if(p.recipient&&p.recipient.id)return String(p.recipient.id);if(p.channel&&p.channel.recipients&&p.channel.recipients.length===1)return String(p.channel.recipients[0]);}f=f.return;n++;}return '';}function uidFromImg(box){if(!box)return '';if(box.tagName==='IMG'){var m0=(box.getAttribute('src')||'').match(/(?:\/avatars|\/users|\/banners)\/(\d{17,20})\//);if(m0)return m0[1];}if(!box.querySelectorAll)return '';var imgs=box.querySelectorAll('img[class*="avatar"][src*="/avatars/"],img[src*="/avatars/"],img[src*="/users/"],img[src*="/banners/"]');for(var i=0;i<imgs.length;i++){var m=(imgs[i].getAttribute('src')||'').match(/(?:\/avatars|\/users|\/banners)\/(\d{17,20})\//);if(m)return m[1];}return '';}function isVis(el){if(!el||!el.getBoundingClientRect)return false;if(el.closest&&el.closest('[class*="hiddenVisually"],[class*="srOnly"],[aria-hidden="true"]'))return false;var r=el.getBoundingClientRect();return r.width>6&&r.height>9;}function cleanTxt(el){if(!el)return '';var cl=el.cloneNode(true);cl.querySelectorAll('.yex-pi').forEach(function(x){x.remove();});return (cl.textContent||'').trim();}function isOwnText(txt){if(!txt)return false;var t=txt.trim().toLowerCase();if(!t)return false;if(liveMyGlobal&&t===liveMyGlobal.toLowerCase())return true;if(liveMyName&&t===liveMyName.toLowerCase())return true;return false;}function uidFromName(el,box){var t1=cleanTxt(el).toLowerCase();if(t1&&liveNames[t1])return liveNames[t1];if(box&&box.querySelectorAll){var tags=box.querySelectorAll('[class*="userTagUsername"],[class*="userTagNoNickname"]');for(var i=0;i<tags.length;i++){var t2=(tags[i].textContent||'').trim().toLowerCase();if(t2&&liveNames[t2])return liveNames[t2];}}return '';}function findBoxFromAv(av){var p=av&&av.parentElement,best=null;for(var i=0;i<13&&p&&p!==document.body;i++){if(p.matches&&p.matches('[role="dialog"],[class*="userPopout"],[class*="userProfileOuter"],[class*="userProfileInner"],[class*="accountProfilePopout"],[class*="profilePreview"],[class*="profileCard"]'))return p;var r=p.getBoundingClientRect();if(r.width>=190&&r.height>=160&&r.width<=860)best=p;if(r.width>860)break;p=p.parentElement;}return best||(av?av.parentElement:null);}var BAD_HEAD=/^(biograf|about me|miembro desde|member since|conexiones|connections|nota|note|roles|actividad|activity|anadir|add |editar|edit |mensaje|message|personaliza|perfiles|tablero|lista de|crea tu|juego|amigos en|servidores en|mutual |ir a |enviar|ver perfil|view profile|compartir|share|en linea|online|ausente|idle|no molestar|desconectado|offline)/i;function findProfTitle(box,avR){var cands=box.querySelectorAll('h1,h2,h3,span,div');var best=null,bestSc=-1e9;for(var i=0;i<cands.length;i++){var el=cands[i];if(el.closest&&el.closest('[id="yex-root"],button,nav,[role="tablist"],svg,.yex-pi'))continue;var hasBlk=false;for(var c=0;c<el.children.length;c++){var ch=el.children[c];if(ch.classList&&ch.classList.contains('yex-pi'))continue;var ct=ch.tagName;if(ct==='DIV'||ct==='H1'||ct==='H2'||ct==='H3'||ct==='P'||ct==='UL'||ct==='SECTION'||ct==='BUTTON'||ct==='IMG'){hasBlk=true;break;}}if(hasBlk)continue;var txt=cleanTxt(el);if(!txt||txt.length>42)continue;var norm=txt.replace(/[\u00f1\u00d1]/g,'n').replace(/[\u00ed\u00cd]/g,'i');if(BAD_HEAD.test(norm)||txt.charCodeAt(0)===191||txt.charAt(0)==='+')continue;if(!isVis(el))continue;var r=el.getBoundingClientRect();if(r.top<avR.bottom-16||r.top>avR.bottom+145)continue;if(r.left<avR.left-35||r.left>avR.right+95)continue;var cs=null;try{cs=getComputedStyle(el);}catch(_){}var fs=cs?parseFloat(cs.fontSize)||0:0;if(fs<15.5)continue;var fw=cs?parseInt(cs.fontWeight,10)||(cs.fontWeight==='bold'?700:400):400;var cls=String(el.className||'').toLowerCase();var sc=fs*10+(fw>=600?45:0)-Math.max(0,r.top-avR.bottom)*1.5-Math.abs(r.left-avR.left)*0.45;if(cls.indexOf('nickname')!==-1||cls.indexOf('displayname')!==-1)sc+=90;if(cls.indexOf('heading-lg')!==-1||cls.indexOf('heading-xl')!==-1)sc+=40;if(el.tagName==='H1')sc+=30;var realCh=0;for(var c2=0;c2<el.children.length;c2++){if(!(el.children[c2].classList&&el.children[c2].classList.contains('yex-pi')))realCh++;}if(realCh===0)sc+=18;if(sc>bestSc){bestSc=sc;best=el;}}return best;}function useSib(el){var p=el&&el.parentElement;if(!p)return false;try{var cp=getComputedStyle(p),ce=getComputedStyle(el);if((cp.display==='flex'||cp.display==='inline-flex')&&cp.flexDirection!=='column'&&cp.flexDirection!=='column-reverse'&&cp.justifyContent!=='space-between'&&ce.flexGrow==='0')return true;}catch(_){}return false;}function clearPI(){document.querySelectorAll('.yex-pi').forEach(function(x){x.remove();});}function putPI(host,cs,sz,isProf){var asSib=isProf&&useSib(host);var exIn=host.querySelector(':scope > .yex-pi');var nx=host.nextElementSibling,exSb=(nx&&nx.classList&&nx.classList.contains('yex-pi'))?nx:null;if(asSib&&exIn){exIn.remove();exIn=null;}if(!asSib&&exSb){exSb.remove();exSb=null;}var ex=asSib?exSb:exIn;if(!cs){if(ex)ex.remove();return;}var keys=orderedKeys(cs);if(!keys.length){if(ex)ex.remove();return;}var sig=sz+':'+(isProf?1:0)+':'+keys.map(function(k){return k+':'+cs[k];}).join(',');if(ex&&ex.getAttribute('data-sig')===sig)return;if(isProf&&!asSib){try{var cs0=getComputedStyle(host);if(cs0.display.indexOf('box')!==-1){host.style.display='inline-flex';host.style.alignItems='center';host.style.flexWrap='wrap';}}catch(_){}}if(!ex){ex=document.createElement('span');ex.className='yex-pi'+(isProf?' yex-pi-p':'');if(asSib)host.insertAdjacentElement('afterend',ex);else host.appendChild(ex);}ex.setAttribute('data-sig',sig);ex.innerHTML=keys.map(function(k){return piSvg(k,cs[k],sz);}).join('');}function updUI(){var mid=getMyId(),cs=mid?getCS(mid):getMySessMap(),keys=orderedKeys(cs),nOn=Object.keys(liveCS).length;var sh=window.__yexShadows||{},liveSh=0;Object.keys(sh).forEach(function(k){if(sh[k]&&sh[k].ws&&sh[k].ws.readyState===1)liveSh++;});var wsLive=!!(window.__yexGatewayWS&&window.__yexGatewayWS.readyState===1);if(gwBadge){gwBadge.textContent=wsLive?'GW LIVE':'BUSCANDO';gwBadge.classList.toggle('ok',wsLive);}if(statS)statS.textContent=CFG.plats.length?((liveSh+1)+'/'+CFG.plats.length):(keys.length?String(keys.length):'REAL');if(statO)statO.textContent=String(nOn);if(statP)statP.textContent=String(pktCnt);if(sessEl){if(keys.length){sessEl.innerHTML=keys.map(function(k){return '<span class="yc-sp">'+piSvg(k,cs[k],13)+'<span>'+(PI_LBL[k]||k).toUpperCase()+'</span></span>';}).join('');}else{sessEl.innerHTML='<span class="yc-sp dim">Sin datos (toca Aplicar)</span>';}}if(prevEl){var pKeys=keys.length?keys:(CFG.plats.length?CFG.plats.map(function(k){return PLATS[k].slot;}):['web','vr','mobile']);var nm=liveMyGlobal||liveMyName||'lander';prevEl.innerHTML='<span class="yc-pname">'+nm+'</span><span class="yex-pi yex-pi-p" style="margin-left:6px">'+pKeys.map(function(k){return piSvg(k,(cs&&cs[k])||'online',CFG.iconSz);}).join('')+'</span>';}}var piTick=0;function scanPI(){try{var pTit=document.querySelector('[class*="panels_"] [class*="panelTitleContainer_"]');if(pTit&&!liveMyName){var pt=cleanTxt(pTit);if(pt&&pt.length<40)liveMyName=pt;}}catch(_){}updUI();if(!CFG.piOn||document.hidden||window.__yex_killed)return;piTick++;var sz=CFG.iconSz||16,mid=getMyId();if(CFG.showSelf){var pEls=document.querySelectorAll('[class*="panels_"] [class*="panelTitleContainer_"]');for(var s=0;s<pEls.length;s++){var pe=pEls[s];if(!pe||pe.__yexPT===piTick)continue;pe.__yexPT=piTick;pe.style.display='inline-flex';pe.style.alignItems='center';var mCs=mid?getCS(mid):getMySessMap();putPI(pe,mCs,Math.max(12,sz-2),false);}}var selArr=[];if(CFG.showChat)selArr.push('[class*="headerText_"]');if(CFG.showList){selArr.push('[class*="nameAndDecorators_"]');selArr.push('[class*="voiceUser_"] [class*="username_"]');}if(selArr.length){var els=document.querySelectorAll(selArr.join(','));for(var i=0;i<els.length;i++){var el=els[i];if(el.closest&&el.closest('[id="yex-root"]'))continue;var isVoice=el.matches&&el.matches('[class*="voiceUser_"] [class*="username_"]');var host=isVoice?el.parentElement:el;if(!host||host.__yexPT===piTick)continue;host.__yexPT=piTick;var rowBox=host.closest('li[id^="chat-messages-"],[role="listitem"],[class*="member_"],[class*="channel_"],[class*="voiceUser_"]')||host.parentElement;var uid=uidFromFiber(el)||uidFromImg(rowBox);var rawN=cleanTxt(el.querySelector('[class*="username_"]')||el);if(uid&&rawN)regName(rawN,uid);if(!uid&&isOwnText(rawN))uid=mid;var cs=uid?getCS(uid):null;putPI(host,cs,Math.max(13,sz-1),false);}}if(CFG.showProf){var avs=document.querySelectorAll('img[src*="/avatars/"],img[src*="/users/"],img[src*="/embed/avatars/"],img[class*="avatar"]');for(var a=0;a<avs.length;a++){var av=avs[a];if(!av||(av.closest&&av.closest('[id="yex-root"]')))continue;var avR=av.getBoundingClientRect();if(avR.width<52||avR.height<52||avR.width>170||avR.height>170)continue;if(Math.abs(avR.width-avR.height)>14)continue;var box=findBoxFromAv(av);if(!box||box.__yexProfTick===piTick)continue;var hd=findProfTitle(box,avR);if(!hd)continue;var bTxt=box.textContent||'';var isSelfBox=bTxt.indexOf('Editar perfil')!==-1||bTxt.indexOf('Edit Profile')!==-1||bTxt.indexOf('Edit User Profile')!==-1||bTxt.indexOf('Cambiar avatar')!==-1||bTxt.indexOf('ir pronombres')!==-1||bTxt.indexOf('Add Pronouns')!==-1||isOwnText(cleanTxt(hd));var pUid=uidFromImg(av)||uidFromFiber(hd)||uidFromFiber(av)||uidFromFiber(box)||uidFromImg(box)||uidFromName(hd,box);if(!pUid&&isSelfBox)pUid=mid;var pCs=pUid?getCS(pUid):(isSelfBox?getMySessMap():null);box.__yexProfTick=piTick;hd.__yexPT=piTick;putPI(hd,pCs,Math.min(20,sz+2),true);}}}function mountConfi(){if(document.getElementById('ym-confi-tab'))return true;var root=document.getElementById('yex-root');if(!root)return false;var navHost=root.querySelector('.ym-side')||root.querySelector('.ym-tabs');var scroll=root.querySelector('.yx-scroll');if(!navHost||!scroll)return false;if(!document.getElementById('yex-confi-css')){var st=document.createElement('style');st.id='yex-confi-css';st.textContent=['.yex-pi{display:inline-flex;align-items:center;gap:4px;margin-left:5px;vertical-align:middle;flex-shrink:0;pointer-events:none;line-height:1}','.yex-pi-p{margin-left:7px;gap:5px;vertical-align:-2px}','.yc-wrap{display:flex;flex-direction:column;gap:8px;padding-bottom:6px}','.yc-hero{border-radius:14px;padding:11px;background:linear-gradient(145deg,rgba(var(--ym-card-rgb,255,255,255),calc(var(--ym-card-op,0.06) + 0.05)),rgba(var(--ym-base-rgb,10,12,18),0.55));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);box-shadow:inset 0 1px 0 rgba(255,255,255,0.10),0 10px 26px rgba(0,0,0,0.28);display:flex;flex-direction:column;gap:9px}','.yc-htop{display:flex;align-items:center;justify-content:space-between;gap:6px}','.yc-hbrand{display:flex;align-items:center;gap:7px;font-size:10px;font-weight:800;letter-spacing:1.1px;color:var(--ym-txt,white)}','.yc-dot{width:8px;height:8px;border-radius:50\x25;background:rgb(148,163,184);box-shadow:0 0 10px currentColor;flex-shrink:0}','.yc-gw{font-size:8.5px;font-weight:800;letter-spacing:0.6px;padding:2px 7px;border-radius:99px;background:rgba(255,255,255,0.08);color:rgba(255,255,255,0.65);border:1px solid rgba(255,255,255,0.12)}','.yc-gw.ok{background:rgba(35,165,90,0.20);color:rgb(52,211,153);border-color:rgba(52,211,153,0.45)}','.yc-srow{display:flex;align-items:center;flex-wrap:wrap;gap:5px}','.yc-sp{display:inline-flex;align-items:center;gap:4px;padding:3px 7px;border-radius:8px;background:rgba(var(--ym-base-rgb,10,12,18),0.52);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.11);font-size:9.5px;font-weight:700;color:var(--ym-txt,white)}','.yc-sp.dim{opacity:0.55;font-weight:500}','.yc-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:5px}','.yc-stat{background:rgba(var(--ym-base-rgb,10,12,18),0.45);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.09);border-radius:9px;padding:5px 4px;text-align:center}','.yc-sk{font-size:7.5px;font-weight:700;letter-spacing:0.7px;opacity:0.52}','.yc-sv{font-size:10.5px;font-weight:800;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc,white);margin-top:1px;font-variant-numeric:tabular-nums}','.yc-shdr{display:flex;align-items:center;justify-content:space-between;margin:4px 2px 0 2px}','.yc-stitle{font-size:9px;font-weight:800;text-transform:uppercase;letter-spacing:1.25px;color:var(--ym-txt,white);opacity:0.55}','.yc-clr{background:rgba(var(--ym-card-rgb,255,255,255),0.07);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.13);color:var(--ym-txt,white);border-radius:99px;padding:2px 8px;font-size:8.5px;font-weight:700;cursor:pointer;opacity:0.85}','.yc-grid{display:grid;grid-template-columns:1fr 1fr;gap:6px}','.yc-card{position:relative;display:flex;align-items:center;gap:8px;padding:8px 9px;border-radius:12px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);box-shadow:inset 0 1px 0 rgba(255,255,255,0.06);cursor:pointer;text-align:left;color:var(--ym-txt,white);transition:all 0.16s cubic-bezier(0.22,1,0.36,1)}','.yc-card:active{transform:scale(0.97)}','.yc-card.on{background:linear-gradient(135deg,rgba(35,165,90,0.22),rgba(var(--ym-acc-rgb,230,236,248),0.10));border-color:rgba(52,211,153,0.58);box-shadow:0 0 14px rgba(35,165,90,0.18),inset 0 1px 0 rgba(255,255,255,0.14)}','.yc-ico{width:28px;height:28px;border-radius:9px;background:rgba(var(--ym-base-rgb,10,12,18),0.50);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);display:flex;align-items:center;justify-content:center;flex-shrink:0;color:rgba(255,255,255,0.72)}','.yc-card.on .yc-ico{background:rgba(35,165,90,0.18);border-color:rgba(52,211,153,0.45);color:rgb(52,211,153)}','.yc-ct{min-width:0;flex:1;display:flex;flex-direction:column;gap:1px}','.yc-cn{font-size:10.5px;font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}','.yc-cs{font-size:8.5px;opacity:0.55;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}','.yc-role{position:absolute;top:5px;right:6px;font-size:7px;font-weight:800;letter-spacing:0.5px;padding:1px 4px;border-radius:4px;background:rgba(52,211,153,0.22);color:rgb(52,211,153);display:none}','.yc-card.on .yc-role{display:block}','.yc-card.extra .yc-role{background:rgba(var(--ym-acc-rgb,230,236,248),0.20);color:var(--ym-acc,white)}','.yc-acts{display:flex;gap:6px}','.yc-go{flex:1;padding:9px 10px;border-radius:11px;border:1px solid rgba(var(--ym-acc-rgb,230,236,248),0.45);background:linear-gradient(135deg,rgba(var(--ym-acc-rgb,230,236,248),0.24),rgba(var(--ym-acc-rgb,230,236,248),0.10));color:var(--ym-txt,white);font-size:11px;font-weight:800;letter-spacing:0.3px;cursor:pointer;box-shadow:0 4px 16px rgba(0,0,0,0.25),inset 0 1px 0 rgba(255,255,255,0.18)}','.yc-go:active{transform:scale(0.98)}','.yc-sync{padding:9px 11px;border-radius:11px;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);background:rgba(var(--ym-card-rgb,255,255,255),calc(var(--ym-card-op,0.06) + 0.03));color:var(--ym-txt,white);font-size:10px;font-weight:700;cursor:pointer}','.yc-stbar{font-size:9.5px;font-weight:700;padding:6px 10px;border-radius:9px;background:rgba(var(--ym-base-rgb,10,12,18),0.48);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);color:rgb(148,163,184);text-align:center;letter-spacing:0.2px}','.yc-prev{border-radius:12px;padding:10px 12px;background:rgba(var(--ym-base-rgb,10,12,18),0.50);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);display:flex;align-items:center;justify-content:space-between;gap:8px}','.yc-plbl{font-size:8.5px;font-weight:700;letter-spacing:0.8px;text-transform:uppercase;opacity:0.52}','.yc-pbox{display:inline-flex;align-items:center}','.yc-pname{font-size:14px;font-weight:800;color:var(--ym-txt,white)}'].join('\n');document.head.appendChild(st);}var isSide=navHost.classList.contains('ym-side');cTab=document.createElement('button');cTab.className='ym-tab';cTab.id='ym-confi-tab';cTab.innerHTML=(isSide?'<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.6.85 1 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1z"/></svg>':'')+'<span>Confi</span>';cPane=document.createElement('div');cPane.className='ym-pane';cPane.id='ym-confi-pane';var cardsHtml=PKEYS.map(function(k){var p=PLATS[k];return '<button class="yc-card" data-pk="'+k+'"><div class="yc-ico">'+piSvg(p.slot,'',16)+'</div><div class="yc-ct"><div class="yc-cn">'+p.name+'</div><div class="yc-cs">'+p.sub+'</div></div><span class="yc-role">MAIN</span></button>';}).join('');var chk=function(id,lbl,val){return '<div class="yx-chk-row"><input type="checkbox" id="'+id+'"'+(val?' checked':'')+'><label for="'+id+'">'+lbl+'</label></div>';};cPane.innerHTML='<div class="yc-wrap"><div class="yc-hero"><div class="yc-htop"><div class="yc-hbrand"><span class="yc-dot" id="yc-dot"></span><span>CONFI ENGINE</span></div><span class="yc-gw" id="yc-gw">BUSCANDO</span></div><div class="yc-srow" id="yc-sess"><span class="yc-sp dim">Iniciando telemetria...</span></div><div class="yc-stats"><div class="yc-stat"><div class="yc-sk">SESIONES</div><div class="yc-sv" id="yc-st-s">--</div></div><div class="yc-stat"><div class="yc-sk">ONLINE</div><div class="yc-sv" id="yc-st-o">0</div></div><div class="yc-stat"><div class="yc-sk">PAQUETES</div><div class="yc-sv" id="yc-st-p">0</div></div></div></div><div class="yc-shdr"><span class="yc-stitle">Multi-Plataforma Spoofer</span><button class="yc-clr" id="yc-clr">Modo Real (OFF)</button></div><div class="yc-grid" id="yc-grid">'+cardsHtml+'</div><div class="yc-acts"><button class="yc-go" id="yc-go">Aplicar y Reconectar</button><button class="yc-sync" id="yc-sync">Sync</button></div><div class="yc-stbar" id="yc-st">Elige 1 o mas plataformas y pulsa Aplicar</div><div class="yc-shdr"><span class="yc-stitle">Platform Indicator (Original)</span></div><div class="yc-prev"><span class="yc-plbl">Vista previa</span><div class="yc-pbox" id="yc-prev"></div></div>'+chk('yc-piOn','Activar Platform Indicator',CFG.piOn)+chk('yc-showProf','Iconos en Perfiles y Popouts',CFG.showProf)+chk('yc-showChat','Iconos en Chat y Mensajes',CFG.showChat)+chk('yc-showList','Iconos en Miembros y Voz',CFG.showList)+chk('yc-showSelf','Iconos en mi Barra Inferior',CFG.showSelf)+'<div class="yx-row"><div class="yx-lbl">Tamano de iconos</div><select id="yc-sz" class="yx-sel"><option value="14">14px (Compacto)</option><option value="16">16px (Original)</option><option value="18">18px (Grande)</option></select></div>'+chk('yc-auto','Auto-Aplicar al abrir el Hook',CFG.autoApply)+'</div>';scroll.appendChild(cPane);navHost.appendChild(cTab);var allTabs=[].slice.call(navHost.querySelectorAll('.ym-tab'));allTabs.forEach(function(tb){if(tb===cTab)return;tb.addEventListener('click',function(){cTab.classList.remove('on');cPane.classList.remove('on');});});cTab.onclick=function(){navHost.querySelectorAll('.ym-tab').forEach(function(b){b.classList.remove('on');});scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});cTab.classList.add('on');cPane.classList.add('on');scroll.scrollTop=0;updUI();scanPI();};var qIn=root.querySelector('\x23ym-q');if(qIn){qIn.addEventListener('input',function(){var q=(qIn.value||'').trim();if(q){cPane.classList.remove('on');}else if(cTab.classList.contains('on')){scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});cPane.classList.add('on');}});}stEl=cPane.querySelector('\x23yc-st');gwBadge=cPane.querySelector('\x23yc-gw');dotEl=cPane.querySelector('\x23yc-dot');sessEl=cPane.querySelector('\x23yc-sess');prevEl=cPane.querySelector('\x23yc-prev');statS=cPane.querySelector('\x23yc-st-s');statO=cPane.querySelector('\x23yc-st-o');statP=cPane.querySelector('\x23yc-st-p');function paintCards(){cPane.querySelectorAll('.yc-card').forEach(function(b){var pk=b.getAttribute('data-pk'),idx=CFG.plats.indexOf(pk),on=idx!==-1;b.classList.toggle('on',on);b.classList.toggle('extra',idx>0);var rl=b.querySelector('.yc-role');if(rl)rl.textContent=idx===0?'MAIN':'EXTRA';});}cPane.querySelectorAll('.yc-card').forEach(function(b){b.onclick=function(){var pk=b.getAttribute('data-pk'),idx=CFG.plats.indexOf(pk);if(idx!==-1){CFG.plats.splice(idx,1);}else{var sl=PLATS[pk].slot;CFG.plats=CFG.plats.filter(function(x){return PLATS[x].slot!==sl;});CFG.plats.push(pk);}paintCards();saveCfg();updUI();setSt(CFG.plats.length?'Listo: '+CFG.plats.map(function(k){return PLATS[k].lbl;}).join(' + ')+' (pulsa Aplicar)':'Modo Real seleccionado (pulsa Aplicar)','rgb(251,191,36)','rgb(251,191,36)');};});paintCards();cPane.querySelector('\x23yc-clr').onclick=function(){CFG.plats=[];paintCards();applyPlats();};cPane.querySelector('\x23yc-go').onclick=applyPlats;cPane.querySelector('\x23yc-sync').onclick=function(){scanWp();syncShadows();scanPI();setSt('Sincronizacion forzada OK','rgb(96,165,250)','rgb(96,165,250)');};var bindC=function(id,key){var e=cPane.querySelector('\x23'+id);if(!e)return;e.onchange=function(){CFG[key]=!!e.checked;saveCfg();if(!CFG.piOn)clearPI();else{clearPI();scanPI();}};};bindC('yc-piOn','piOn');bindC('yc-showProf','showProf');bindC('yc-showChat','showChat');bindC('yc-showList','showList');bindC('yc-showSelf','showSelf');bindC('yc-auto','autoApply');var szSel=cPane.querySelector('\x23yc-sz');if(szSel){szSel.value=String(CFG.iconSz||16);szSel.onchange=function(){CFG.iconSz=parseInt(szSel.value,10)||16;saveCfg();clearPI();scanPI();};}updUI();return true;}scanWp();if(!mountConfi()){var tries=0,mt=setInterval(function(){tries++;if(mountConfi()||tries>45){clearInterval(mt);scanPI();}},140);}else{scanPI();}if(window.__landerHookUIMode!=="stealth-ui")piTimer=setInterval(scanPI,850);if(CFG.autoApply&&CFG.plats.length){setTimeout(applyPlats,900);}var pSt=window.__yexBgStop;window.__yexBgStop=function(){closeShadows();if(piTimer){clearInterval(piTimer);piTimer=null;}clearPI();window.__yexConfiInit=false;window.__yexConfiPkt=null;window.__yexConfiNewWS=null;window.__yexConfiOnEv=null;window.__yexConfiSend=null;['yex-confi-css','ym-confi-tab','ym-confi-pane'].forEach(function(id){var e=document.getElementById(id);if(e)e.remove();});if(pSt)try{pSt();}catch(_){}};})();}catch(e){if(typeof yexErr==="function")yexErr("confi",e);}/*__YEX_CONFI_E__*/

















/*__YEX_TM_MOD_S__*/try{(function __yexTM_BOOTSTRAP(){if(window.__yexTMInit)return;window.__yexTMInit=true;var DEF_P={useMichSet:false,eqProOn:true,studioFxOn:false,eqProHP:75,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0};Object.keys(DEF_P).forEach(function(k){if(P[k]===undefined)P[k]=DEF_P[k];});try{var _sv=JSON.parse(localStorage.getItem('yex_params_v1')||'{}');if(_sv&&typeof _sv==='object'){Object.keys(DEF_P).forEach(function(k){if(typeof _sv[k]===typeof DEF_P[k])P[k]=_sv[k];});}if(!localStorage.getItem('yex_v9_clean')){P.studioFxOn=false;localStorage.setItem('yex_v9_clean','1');}if(!localStorage.getItem('yex_v97_clean_pm')){try{var _s97=JSON.parse(localStorage.getItem('yex_params_v1')||'{}');delete _s97.powerModule;delete _s97.modVol;localStorage.setItem('yex_params_v1',JSON.stringify(_s97));}catch(_){}localStorage.setItem('yex_v97_clean_pm','1');}}catch(_){}function WK_TM_DSP(){class TmDsp extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.kind=0;this.mode=0;this.tgtG=1;this.curG=1;this.limG=1;this.env=0;this.g=1;this.hold=0;this.dcXL=0;this.dcYL=0;this.dcXR=0;this.dcYR=0;this.recOn=false;this.rL=null;this.rR=null;this.rPos=0;this.pAtt=1-Math.exp(-1/(0.001*this.sr));this.pRel=1-Math.exp(-1/(0.150*this.sr));this.hMax=Math.round(0.030*this.sr);this.aAtt=1-Math.exp(-1/(0.001*this.sr));this.aRel=1-Math.exp(-1/(0.001*this.sr));this.lAtt=1-Math.exp(-1/(0.0002*this.sr));this.lRel=1-Math.exp(-1/(0.075*this.sr));this.port.onmessage=function(e){var d=e.data;if(!d)return;if(d.kind!==undefined)this.kind=d.kind|0;if(d.mode!==undefined)this.mode=d.mode|0;if(d.gain!==undefined)this.tgtG=Math.max(0,Math.min(30,Number(d.gain)||0));if(d.rec!==undefined){if(!d.rec&&this.recOn){if(this.rL&&this.rPos>0){this.port.postMessage({ch:1,l:this.rL.slice(0,this.rPos),r:this.rR.slice(0,this.rPos),end:1});this.rPos=0;}else{this.port.postMessage({end:1});}}this.recOn=!!d.rec;}}.bind(this);}ft(z){if(z>=3)return 1;var z2=z*z;return z*(27+z2)/(27+9*z2);}process(inp,out){var i=inp[0],o=out[0];if(!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;var len=iL.length,kd=this.kind;if(kd===3){if(this.recOn){if(!this.rL){this.rL=new Float32Array(2048);this.rR=new Float32Array(2048);this.rPos=0;}var rL=this.rL,rR=this.rR,rp=this.rPos;for(var rk=0;rk<len;rk++){var rl=iL[rk];if(rl!==rl)rl=0;var rr=iR?iR[rk]:rl;if(rr!==rr)rr=0;rL[rp]=rl;rR[rp]=rr;rp++;if(rp>=2048){this.port.postMessage({ch:1,l:rL.slice(0),r:rR.slice(0)});rp=0;}}this.rPos=rp;}oL.fill(0);if(oR)oR.fill(0);return true;}if(kd===1){var env=this.env,g=this.g,h=this.hold,att=this.pAtt,rel=this.pRel,hMax=this.hMax,thr=0.03438,minG=0.000176;for(var k=0;k<len;k++){var sL=iL[k],sR=iR?iR[k]:sL;if(sL!==sL)sL=0;if(sR!==sR)sR=0;var aL=sL<0?-sL:sL,aR=sR<0?-sR:sR,pk=aL>aR?aL:aR;env+=(pk-env)*(pk>env?att:rel);var tgt=1;if(env>=thr){h=hMax;tgt=1;}else if(h>0){h--;tgt=1;}else{var r=env/thr,r2=r*r,r4=r2*r2,r9=r4*r4*r;tgt=r9<minG?minG:r9;}g+=(tgt-g)*(tgt>g?att:rel);oL[k]=sL*g;if(oR)oR[k]=sR*g;}this.env=env;this.g=g;this.hold=h;return true;}if(kd===2){var e2=this.env,aa=this.aAtt,ar=this.aRel,thr2=0.01,slp=0.100504,k4=2.828428;for(var k2=0;k2<len;k2++){var sL2=iL[k2],sR2=iR?iR[k2]:sL2;if(sL2!==sL2)sL2=0;if(sR2!==sR2)sR2=0;var aL2=sL2<0?-sL2:sL2,aR2=sR2<0?-sR2:sR2,pk2=aL2>aR2?aL2:aR2;e2+=(pk2-e2)*(pk2>e2?aa:ar);var g2=1;if(e2<0.05){var d=Math.log((e2+1e-7)/thr2),sd=0.5*(d-Math.sqrt(d*d+k4));g2=Math.exp(slp*sd);if(g2>1)g2=1;else if(g2<0.02)g2=0.02;}oL[k2]=sL2*g2;if(oR)oR[k2]=sR2*g2;}this.env=e2;return true;}var m=this.mode,tgtG=this.tgtG,curG=this.curG;if(m===0&&Math.abs(tgtG-1)<0.0005&&Math.abs(curG-1)<0.0005){this.curG=1;this.limG=1;oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var limG=this.limG,dcXL=this.dcXL,dcYL=this.dcYL,dcXR=this.dcXR,dcYR=this.dcYR,clean=(m<=1);for(var k3=0;k3<len;k3++){curG+=(tgtG-curG)*0.008;var sL3=iL[k3];if(sL3!==sL3)sL3=0;var sR3=iR?iR[k3]:sL3;if(sR3!==sR3)sR3=0;var xL,xR;if(clean){xL=sL3*curG;xR=sR3*curG;}else{var dL=sL3-dcXL+0.997*dcYL;dcXL=sL3;dcYL=dL;var dR=sR3-dcXR+0.997*dcYR;dcXR=sR3;dcYR=dR;xL=dL*curG;xR=dR*curG;}if(xL>32)xL=32;else if(xL<-32)xL=-32;if(xR>32)xR=32;else if(xR<-32)xR=-32;oL[k3]=xL===xL?xL:0;if(oR)oR[k3]=xR===xR?xR:0;}this.curG=curG;this.limG=limG;this.dcXL=dcXL;this.dcYL=dcYL;this.dcXR=dcXR;this.dcYR=dcYR;return true;}}registerProcessor('tm-dsp',TmDsp);}function loadTMWLs(ctx){if(!ctx||!ctx.audioWorklet||C._tmWLCtx===ctx)return Promise.resolve();try{var src='('+WK_TM_DSP.toString()+')();';var bl=new Blob([src],{type:'application/javascript'}),u=URL.createObjectURL(bl);var du='data:application/javascript;base64,'+btoa(unescape(encodeURIComponent(src)));return ctx.audioWorklet.addModule(u).then(function(){setTimeout(function(){try{URL.revokeObjectURL(u);}catch(_){}},5000);C._tmWLCtx=ctx;}).catch(function(){try{URL.revokeObjectURL(u);}catch(_){}return ctx.audioWorklet.addModule(du).then(function(){C._tmWLCtx=ctx;}).catch(function(){});});}catch(_){return Promise.resolve();}}var _oLW=C.loadWorklets;C.loadWorklets=function(ctx){return _oLW.call(this,ctx).then(function(){return loadTMWLs(ctx);});};function s2(n){if(n)try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;}function mkBq(ctx,tp,f,g,q){var b=s2(ctx.createBiquadFilter());b.type=tp;b.frequency.value=f;if(g!==undefined)b.gain.value=g;if(q!==undefined)b.Q.value=q;return b;}function mkWider(ctx,amt){var inp=s2(ctx.createGain()),out=s2(ctx.createGain()),sp=ctx.createChannelSplitter(2),mg=ctx.createChannelMerger(2),sum=ctx.createGain();sum.gain.value=0.5;var hp=ctx.createBiquadFilter();hp.type='highpass';hp.frequency.value=150;hp.Q.value=0.7;var freqs=[220,680,1950,5200],aps=[],prev=hp;for(var i=0;i<freqs.length;i++){var ap=ctx.createBiquadFilter();ap.type='allpass';ap.frequency.value=freqs[i];ap.Q.value=0.72;prev.connect(ap);prev=ap;aps.push(ap);}var gL=ctx.createGain();gL.gain.value=amt;var gR=ctx.createGain();gR.gain.value=-amt;inp.connect(sp);sp.connect(mg,0,0);sp.connect(mg,1,1);sp.connect(sum,0);sp.connect(sum,1);sum.connect(hp);prev.connect(gL);prev.connect(gR);gL.connect(mg,0,0);gR.connect(mg,0,1);mg.connect(out);return{in:inp,out:out,all:[inp,out,sp,mg,sum,hp,gL,gR].concat(aps)};}function mkRvbSolo(ctx){var inp=s2(ctx.createGain()),out=s2(ctx.createGain()),dry=s2(ctx.createGain()),wet=s2(ctx.createGain()),hp=mkBq(ctx,'highpass',350,0,0.7),lp=mkBq(ctx,'lowpass',11000,0,0.7);dry.gain.value=0.965;wet.gain.value=0.035;var conv=ctx.createConvolver();conv.normalize=true;var sr=ctx.sampleRate||48000,len=Math.floor(sr*0.28),buf=ctx.createBuffer(2,len,sr);for(var ch=0;ch<2;ch++){var d=buf.getChannelData(ch),er=[0.006,0.011,0.017,0.024];for(var e=0;e<er.length;e++){var idx=Math.floor((er[e]+(ch?0.0012:0))*sr);if(idx<len)d[idx]+=(ch&&(e&1)?-0.45:0.45)*Math.exp(-e*0.35);}for(var i=0;i<len;i++){var t=i/len;d[i]+=(Math.random()*2-1)*Math.pow(1-t,3.4)*0.6;}}conv.buffer=buf;inp.connect(dry);dry.connect(out);inp.connect(hp);hp.connect(conv);conv.connect(lp);lp.connect(wet);wet.connect(out);return{in:inp,out:out,all:[inp,out,dry,wet,hp,lp,conv]};}function mkApoClip(ctx){var ws=s2(ctx.createWaveShaper());ws.curve=null;ws.oversample='none';return ws;}function protectOutTrack(tr){if(!tr||tr.__yexStopSafe)return tr;tr.__yexStopSafe=true;try{Object.defineProperty(tr,'label',{configurable:true,get:function(){return 'Micrófono (Yeti X)';}});}catch(_){}try{tr.applyConstraints=function(){return Promise.resolve();};}catch(_){}try{var _oStop=tr.stop?tr.stop.bind(tr):null;tr.__yexRealStop=_oStop;tr.stop=function(){if(window.__yex_killed||C._allowMasterStop){if(_oStop)return _oStop();}};}catch(_){}return tr;}function bindOutTrackMute(tr){if(!tr||tr.__yexHooked)return;try{tr.__yexHooked=true;var _e=tr.enabled;Object.defineProperty(tr,'enabled',{configurable:true,get:function(){return _e;},set:function(v){_e=v;try{if(v===false&&(Date.now()-(window.__yexRegSwitchAt||0)<2500)&&!window.__yexSelfMuted){_e=true;return;}C.handleMute(v===false);}catch(_){}}});}catch(_){}}function getLiveOutTrack(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed')return null;if(C._masterDest&&C._masterDest.stream){var mtr=C._masterDest.stream.getAudioTracks()[0];if(mtr&&mtr.readyState==='live'){protectOutTrack(mtr);return mtr;}}var tr=b.dest&&b.dest.stream&&b.dest.stream.getAudioTracks()[0];if(tr&&tr.readyState==='live'){protectOutTrack(tr);return tr;}try{var tap=b._finalTap||C._postAtten||C._force2chNode||C.finalGain;if(!tap)return null;var oldD=b.dest;var nd=ctx.createMediaStreamDestination();try{nd.channelCount=2;nd.channelCountMode='explicit';nd.channelInterpretation='speakers';}catch(_){}if(oldD)try{tap.disconnect(oldD);}catch(_){}tap.connect(nd);b.dest=nd;C.processedStream=nd.stream;var nt=nd.stream.getAudioTracks()[0];if(nt){C._outTrack=nt;protectOutTrack(nt);bindOutTrackMute(nt);}return nt||null;}catch(_){return null;}}window.__yexGetLiveOutTrack=getLiveOutTrack;function pruneDeadPCs(){if(typeof NET==='undefined'||!NET.pcs)return;NET.pcs=NET.pcs.filter(function(pc){try{return pc&&pc.connectionState!=='closed'&&pc.connectionState!=='failed'&&pc.signalingState!=='closed';}catch(_){return false;}});}function reacquireRawMic(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed'||!b.micSourceGain||!window.__yex_nativeGUM||C._reacRaw)return;var now=Date.now();if(now-(C._lastReacRaw||0)<3000)return;C._reacRaw=true;C._lastReacRaw=now;window.__yex_nativeGUM({audio:{echoCancellation:false,noiseSuppression:false,autoGainControl:false,channelCount:2}}).then(function(raw){C._reacRaw=false;if(window.__yex_killed||!window.BienNodes||!C.engineCtx||C.engineCtx.state==='closed')return;var ns=C.engineCtx.createMediaStreamSource(raw);try{if(window.BienNodes.source)window.BienNodes.source.disconnect();}catch(_){}var _mTgt=(C._isFastBus&&C._fbMicMuteGain)?C._fbMicMuteGain:(C.micOnlyMute||window.BienNodes.micSourceGain);ns.connect(_mTgt);window.BienNodes.source=ns;C._rawStream=raw;C._rawTrack=raw.getAudioTracks()[0]||null;if(typeof C.update==='function')try{C.update();}catch(_){}}).catch(function(){C._reacRaw=false;});}function healRegion(targetPc){if(window.__yex_killed)return;if(!C||!C._dspEngaged||!C._needsAnyProcessing())return;var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed')return;if(ctx.state!=='running')ctx.resume().catch(function(){});if(C._rawTrack&&C._rawTrack.readyState==='ended')reacquireRawMic();var liveTr=getLiveOutTrack();if(!liveTr)return;if(!window.__yexSelfMuted&&!P.micMutedManual&&P.micMuted){P.micMuted=false;C._lastMuteState=false;try{liveTr.enabled=true;}catch(_){}C.update();}pruneDeadPCs();var pc=targetPc||window.__yexLatestPC;if(!pc||pc.connectionState!=='connected'||pc.signalingState==='closed')return;var now=Date.now();if(pc.__yexLastHealAt&&(now-pc.__yexLastHealAt)<2000)return;pc.__yexLastHealAt=now;var fnRT=window.__yexOrigRT||(window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack);var br=Math.max(384000,P.bitrate||384000);try{var sns=pc.getSenders?pc.getSenders():[];for(var j=0;j<sns.length;j++){var sn=sns[j],st=sn&&sn.track;if(!st||st.kind!=='audio')continue;if(fnRT&&(st!==liveTr||st.readyState!=='live')){try{fnRT.call(sn,liveTr).catch(function(){});}catch(_){}}try{if(sn.__yexAppliedBr!==br&&sn.getParameters&&sn.setParameters){var pr=sn.getParameters();if(pr&&pr.encodings&&pr.encodings.length){var enc=pr.encodings[0];if(enc.maxBitrate!==br||enc.priority!=='high'){enc.maxBitrate=br;enc.priority='high';enc.networkPriority='high';sn.__yexAppliedBr=br;sn.setParameters(pr).catch(function(){sn.__yexAppliedBr=0;});}else{sn.__yexAppliedBr=br;}}}}catch(_){}}}catch(_){}if(window.__yexPurgeDeadTracks)window.__yexPurgeDeadTracks(null);}function stopRegWatch(){if(window.__yexRegWatch){clearInterval(window.__yexRegWatch);window.__yexRegWatch=null;}}function startRegWatch(){stopRegWatch();}window.__yexHealRegion=healRegion;window.__yexOnRegionPC=function(pc){healRegion(pc);startRegWatch();};function ensureStudioFx(b,ctx){var tm=b._tm;if(tm.stFx)return tm.stFx;var reg=function(x){if(x)tm.all.push(x);return x;};var inp=reg(s2(ctx.createGain()));inp.gain.value=1;var wrm=reg(mkBq(ctx,'lowshelf',125,1.4,0.6));var box=reg(mkBq(ctx,'peaking',360,-1.6,1.3));var slk=reg(mkBq(ctx,'highshelf',11000,2.4,0.6));var dry=reg(s2(ctx.createGain()));dry.gain.value=0.76;var wet=reg(s2(ctx.createGain()));wet.gain.value=0.24;var sat=reg(s2(ctx.createWaveShaper()));var cv=new Float32Array(1025);for(var i=0;i<1025;i++){var x=(i*2)/1024-1;cv[i]=Math.tanh((x+0.085*x*x)*1.12)/1.12;}sat.curve=cv;sat.oversample='none';var shp=reg(mkBq(ctx,'highpass',180,0,0.7));var mix=reg(s2(ctx.createGain()));mix.gain.value=1;var cmp=reg(s2(ctx.createDynamicsCompressor()));cmp.threshold.value=-19;cmp.knee.value=18;cmp.ratio.value=2.5;cmp.attack.value=0.012;cmp.release.value=0.14;var out=reg(s2(ctx.createGain()));out.gain.value=1.22;inp.connect(wrm);wrm.connect(box);box.connect(slk);slk.connect(dry);dry.connect(mix);slk.connect(sat);sat.connect(shp);shp.connect(wet);wet.connect(mix);mix.connect(cmp);cmp.connect(out);tm.stFx={in:inp,out:out};return tm.stFx;}function ensureTalk(b,ctx){var tm=b._tm;if(tm.talk)return tm.talk;var reg=function(x){if(x)tm.all.push(x);return x;};var tIn=reg(s2(ctx.createGain()));tIn.gain.value=1;var tProG=reg(C.createNode(ctx,'tm-dsp'));if(tProG.port)try{tProG.port.postMessage({kind:1});}catch(_){}var tQ3Lo=reg(mkBq(ctx,'lowshelf',165,5.6,0.707));var tQ3Hi=reg(mkBq(ctx,'highshelf',175,-5.8,0.707));var tQ3Gr=reg(mkBq(ctx,'peaking',7800,7.0,0.72));var tAtk=reg(C.createNode(ctx,'tm-dsp'));if(tAtk.port)try{tAtk.port.postMessage({kind:2});}catch(_){}var tBqL=reg(mkBq(ctx,'lowshelf',100,3.5,0.5));var tBqM=reg(mkBq(ctx,'peaking',1000,-7.0,0.55));var tBqH=reg(mkBq(ctx,'highshelf',10000,5.5,0.5));var tWid=mkWider(ctx,0.062);tWid.all.forEach(reg);var tRvb=mkRvbSolo(ctx);tRvb.all.forEach(reg);var tOut=reg(s2(ctx.createGain()));tOut.gain.value=1.0;tIn.connect(tProG);tProG.connect(tQ3Lo);tQ3Lo.connect(tQ3Hi);tQ3Hi.connect(tQ3Gr);tQ3Gr.connect(tAtk);tAtk.connect(tBqL);tBqL.connect(tBqM);tBqM.connect(tBqH);tBqH.connect(tWid.in);tWid.out.connect(tRvb.in);tRvb.out.connect(tOut);tm.talk={in:tIn,out:tOut};return tm.talk;}function ensureMich(b,ctx){var tm=b._tm;if(tm.mich)return tm.mich;var reg=function(x){if(x)tm.all.push(x);return x;};var mIn=reg(s2(ctx.createGain()));mIn.gain.value=1;var mSub=reg(mkBq(ctx,'highpass',45,0,0.707));var mQ4=reg(mkBq(ctx,'peaking',170.1,-5.85,1.0));var mWid=mkWider(ctx,0.24);mWid.all.forEach(reg);var mQ3a1=reg(mkBq(ctx,'peaking',5540.7,3.02,1.0));var mQ3a2=reg(mkBq(ctx,'peaking',477.0,-1.14,1.0));var mQ3a3=reg(mkBq(ctx,'peaking',1831.6,4.33,1.0));var mLdL=reg(mkBq(ctx,'lowshelf',65,7.5,0.55));var mLdH=reg(mkBq(ctx,'highshelf',10000,3.8,0.65));var mLdAtt=reg(s2(ctx.createGain()));mLdAtt.gain.value=0.42;var mPre1=reg(s2(ctx.createGain()));mPre1.gain.value=10;var mQ3b1L=reg(mkBq(ctx,'lowshelf',2895.7,-3.245,0.308));var mQ3b1H=reg(mkBq(ctx,'highshelf',2895.7,3.245,0.308));var mQ3b2=reg(mkBq(ctx,'peaking',127.8,-7.405,2.02));var mQ3b3=reg(mkBq(ctx,'highshelf',1200,-2.0,0.32));var mPre2=reg(s2(ctx.createGain()));mPre2.gain.value=10;var mQ3c1=reg(mkBq(ctx,'peaking',42.65,3.347,0.316));var mQ3c2=reg(mkBq(ctx,'peaking',611.25,1.878,0.472));var mQ3c3=reg(mkBq(ctx,'peaking',2323.2,-3.673,0.123));var mDc=reg(mkBq(ctx,'highpass',20,0,0.707));var mClip=reg(mkApoClip(ctx));var mOut=reg(s2(ctx.createGain()));mOut.gain.value=1;mIn.connect(mSub);mSub.connect(mQ4);mQ4.connect(mWid.in);mWid.out.connect(mQ3a1);mQ3a1.connect(mQ3a2);mQ3a2.connect(mQ3a3);mQ3a3.connect(mLdL);mLdL.connect(mLdH);mLdH.connect(mLdAtt);mLdAtt.connect(mPre1);mPre1.connect(mQ3b1L);mQ3b1L.connect(mQ3b1H);mQ3b1H.connect(mQ3b2);mQ3b2.connect(mQ3b3);mQ3b3.connect(mPre2);mPre2.connect(mQ3c1);mQ3c1.connect(mQ3c2);mQ3c2.connect(mQ3c3);mQ3c3.connect(mDc);mDc.connect(mClip);mClip.connect(mOut);tm.mich={in:mIn,pre2:mPre2,out:mOut};return tm.mich;}function wireTM(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus||!b.micRouter||!b.micRouter.out||!b.preamp||!C.preStereoBoost)return;if(ctx.audioWorklet&&C._fullBuiltWithWorklets&&C._tmWLCtx!==ctx){loadTMWLs(ctx).then(function(){wireTM();syncTM();});return;}if(b._tmWired)return;b._tmWired=true;var all=[],reg=function(x){if(x)all.push(x);return x;};var stockIn=reg(s2(ctx.createGain()));stockIn.gain.value=1;try{b.micRouter.out.disconnect(b.preamp);}catch(_){}b.micRouter.out.connect(stockIn);stockIn.connect(b.preamp);var eqIn=reg(s2(ctx.createGain()));eqIn.gain.value=1;var fHP=reg(mkBq(ctx,'highpass',20,0,0.707));var fSub=reg(mkBq(ctx,'lowshelf',85,0,0.65));var fBody=reg(mkBq(ctx,'peaking',200,0,1.1));var fMud=reg(mkBq(ctx,'peaking',480,0,1.4));var fMid=reg(mkBq(ctx,'peaking',1400,0,1.0));var fPres=reg(mkBq(ctx,'peaking',3200,0,0.95));var fDeEss=reg(mkBq(ctx,'peaking',6800,0,2.4));var fAir=reg(mkBq(ctx,'highshelf',11500,0,0.65));var eqOut=reg(s2(ctx.createGain()));eqOut.gain.value=1;eqIn.connect(fHP);fHP.connect(fSub);fSub.connect(fBody);fBody.connect(fMud);fMud.connect(fMid);fMid.connect(fPres);fPres.connect(fDeEss);fDeEss.connect(fAir);fAir.connect(eqOut);if(b.krystalWMix&&b.krystalWDry){try{b.krystalWMix.disconnect();}catch(_){}try{b.krystalWDry.disconnect();}catch(_){}b.krystalWMix.connect(eqIn);b.krystalWDry.connect(eqIn);}eqOut.connect(C.preStereoBoost);b._tm={stockIn:stockIn,eqIn:eqIn,eqOut:eqOut,eqTail:fAir,eq:{hp:fHP,sub:fSub,body:fBody,mud:fMud,mid:fMid,pres:fPres,deess:fDeEss,air:fAir},stFx:null,stOn:false,talk:null,mich:null,route:'stock',all:all};}function setRoute(b,ctx,tgt){var tm=b._tm;if(!tm||tm.route===tgt)return;if(tm.route==='stock'){try{b.micRouter.out.disconnect(tm.stockIn);}catch(_){}}else if(tm.route==='talk'&&tm.talk){try{b.micRouter.out.disconnect(tm.talk.in);}catch(_){}try{tm.talk.out.disconnect(tm.eqIn);}catch(_){}}else if(tm.route==='mich'&&tm.mich){try{b.micRouter.out.disconnect(tm.mich.in);}catch(_){}try{tm.mich.out.disconnect(tm.eqIn);}catch(_){}}if(tgt==='stock'){b.micRouter.out.connect(tm.stockIn);}else if(tgt==='talk'){var tk=ensureTalk(b,ctx);b.micRouter.out.connect(tk.in);tk.out.connect(tm.eqIn);}else if(tgt==='mich'){var mc=ensureMich(b,ctx);b.micRouter.out.connect(mc.in);mc.out.connect(tm.eqIn);}tm.route=tgt;}function setStRoute(b,ctx,wantOn){var tm=b._tm;if(!tm||tm.stOn===wantOn)return;if(wantOn){var sf=ensureStudioFx(b,ctx);try{tm.eqTail.disconnect(tm.eqOut);}catch(_){}tm.eqTail.connect(sf.in);sf.out.connect(tm.eqOut);}else if(tm.stFx){try{tm.eqTail.disconnect(tm.stFx.in);}catch(_){}try{tm.stFx.out.disconnect(tm.eqOut);}catch(_){}tm.eqTail.connect(tm.eqOut);}tm.stOn=wantOn;}function syncTM(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus)return;if(!b._tmWired)wireTM();var tm=b._tm;if(!tm)return;var t0=ctx.currentTime,sp=function(pr,v){if(!pr)return;try{pr.cancelScheduledValues(t0);pr.setTargetAtTime(v,t0,0.015);}catch(_){pr.value=v;}};var isT=!!P.preset2Active,isM=!!P.useMichSet&&!isT,gDb=P.gain||0;setRoute(b,ctx,isT?'talk':(isM?'mich':'stock'));var eqOn=!!P.eqProOn;var anyEq=eqOn&&(P.eqProSub||P.eqProBody||P.eqProMud||P.eqProMid||P.eqProPres||P.eqProDeEss||P.eqProAir);var hpHz=(eqOn&&((!isT&&!isM)||anyEq||(P.eqProHP&&P.eqProHP!==75)))?Math.max(20,Math.min(250,P.eqProHP||75)):20;if(P.preset1Active&&hpHz<188)hpHz=188;sp(tm.eq.hp.frequency,hpHz);sp(tm.eq.sub.gain,eqOn?(P.eqProSub||0):0);sp(tm.eq.body.gain,eqOn?(P.eqProBody||0):0);sp(tm.eq.mud.gain,eqOn?(P.eqProMud||0):0);sp(tm.eq.mid.gain,eqOn?(P.eqProMid||0):0);sp(tm.eq.pres.gain,eqOn?(P.eqProPres||0):0);sp(tm.eq.deess.gain,eqOn?(P.eqProDeEss||0):0);sp(tm.eq.air.gain,eqOn?(P.eqProAir||0):0);setStRoute(b,ctx,!!P.studioFxOn);if(eqOn&&!isT&&!isM&&!P.useBlazin&&!P.micYetiClassic){if(b.eq1)sp(b.eq1.gain,0);if(b.eq2)sp(b.eq2.gain,0);if(b.eq3)sp(b.eq3.gain,0);if(b.eq5)sp(b.eq5.gain,0);if(b.bassShelf)sp(b.bassShelf.gain,0);if(b.trebleShelf)sp(b.trebleShelf.gain,0);}if(isT&&tm.talk){sp(tm.talk.in.gain,Math.pow(10,Math.max(-24,Math.min(20,gDb))/20));if(b.n_mic_gain)sp(b.n_mic_gain.gain,1);if(C.masterMakeup)sp(C.masterMakeup.gain,1.0);}else if(isM&&tm.mich){sp(tm.mich.pre2.gain,10*Math.pow(10,Math.max(-30,Math.min(24,gDb))/20));if(b.n_mic_gain)sp(b.n_mic_gain.gain,1);if(C.masterMakeup)sp(C.masterMakeup.gain,1.0);}if(C.masterLimiter){if(isT||isM){C.masterLimiter.threshold.value=0;C.masterLimiter.ratio.value=1;C.masterLimiter.knee.value=0;}}}if(typeof window.__yexSyncAO==='function'&&!window.__yexSyncAOTM){var _oSAO=window.__yexSyncAO;window.__yexSyncAOTM=true;window.__yexSyncAO=function(){_oSAO();if((P.preset2Active||P.useMichSet)&&C.masterLimiter){C.masterLimiter.threshold.value=0;C.masterLimiter.ratio.value=1;C.masterLimiter.knee.value=0;}};}function eqMagDb(tp,f0,gDb,Q,f){if(tp!=='highpass'&&Math.abs(gDb)<0.01)return 0;var w0=6.2831853*f0/48000,cw0=Math.cos(w0),sw0=Math.sin(w0),b0,b1,b2,a0,a1,a2,al,A,t;if(tp==='highpass'){al=sw0/(2*Q);b0=(1+cw0)*0.5;b1=-(1+cw0);b2=b0;a0=1+al;a1=-2*cw0;a2=1-al;}else if(tp==='peaking'){A=Math.pow(10,gDb/40);al=sw0/(2*Q);b0=1+al*A;b1=-2*cw0;b2=1-al*A;a0=1+al/A;a1=-2*cw0;a2=1-al/A;}else if(tp==='lowshelf'){A=Math.pow(10,gDb/40);al=sw0*0.70710678;t=2*Math.sqrt(A)*al;b0=A*((A+1)-(A-1)*cw0+t);b1=2*A*((A-1)-(A+1)*cw0);b2=A*((A+1)-(A-1)*cw0-t);a0=(A+1)+(A-1)*cw0+t;a1=-2*((A-1)+(A+1)*cw0);a2=(A+1)+(A-1)*cw0-t;}else{A=Math.pow(10,gDb/40);al=sw0*0.70710678;t=2*Math.sqrt(A)*al;b0=A*((A+1)+(A-1)*cw0+t);b1=-2*A*((A-1)+(A+1)*cw0);b2=A*((A+1)+(A-1)*cw0-t);a0=(A+1)-(A-1)*cw0+t;a1=2*((A-1)-(A+1)*cw0);a2=(A+1)-(A-1)*cw0-t;}var w=6.2831853*f/48000,c1=Math.cos(w),sn1=Math.sin(w),c2=2*c1*c1-1,sn2=2*sn1*c1;var nr=b0+b1*c1+b2*c2,ni=-(b1*sn1+b2*sn2),dr=a0+a1*c1+a2*c2,di=-(a1*sn1+a2*sn2);return 10*Math.log10((nr*nr+ni*ni+1e-18)/(dr*dr+di*di+1e-18));}var EQ_BANDS=[{k:'eqProSub',lbl:'Bajos 85Hz',tp:'lowshelf',f:85,q:0.65,min:-12,max:12,col:'rgb(244,63,94)'},{k:'eqProBody',lbl:'Body 200Hz',tp:'peaking',f:200,q:1.1,min:-12,max:12,col:'rgb(251,146,60)'},{k:'eqProMud',lbl:'Mud 480Hz',tp:'peaking',f:480,q:1.4,min:-12,max:12,col:'rgb(250,204,21)'},{k:'eqProMid',lbl:'Medios 1.4k',tp:'peaking',f:1400,q:1.0,min:-12,max:12,col:'rgb(52,211,153)'},{k:'eqProPres',lbl:'Pres 3.2k',tp:'peaking',f:3200,q:0.95,min:-12,max:12,col:'rgb(56,189,248)'},{k:'eqProDeEss',lbl:'De-Ess 6.8k',tp:'peaking',f:6800,q:2.4,min:-12,max:6,col:'rgb(167,139,250)'},{k:'eqProAir',lbl:'Aire 11.5k',tp:'highshelf',f:11500,q:0.65,min:-12,max:12,col:'rgb(244,114,182)'}];var EQ_PRE={flat:{eqProHP:20,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0,studioFxOn:false},radio:{eqProHP:75,eqProSub:2.0,eqProBody:1.5,eqProMud:-3.2,eqProMid:0.8,eqProPres:2.8,eqProDeEss:-2.0,eqProAir:3.5,studioFxOn:true},clara:{eqProHP:85,eqProSub:-1.0,eqProBody:0.5,eqProMud:-3.5,eqProMid:1.5,eqProPres:3.8,eqProDeEss:-2.5,eqProAir:4.0,studioFxOn:true},grave:{eqProHP:55,eqProSub:3.8,eqProBody:2.4,eqProMud:-2.8,eqProMid:-0.5,eqProPres:2.0,eqProDeEss:-1.5,eqProAir:2.2,studioFxOn:true},bardo:{eqProHP:125,eqProSub:-2.5,eqProBody:-1.0,eqProMud:-4.5,eqProMid:2.5,eqProPres:5.5,eqProDeEss:-1.0,eqProAir:3.0}};function drawEqCvs(){var cvs=document.getElementById('yeq-cvs');if(!cvs)return;var dpr=Math.min(2,window.devicePixelRatio||1),W=cvs.clientWidth||260,H=cvs.clientHeight||106;if(cvs.width!==Math.round(W*dpr)||cvs.height!==Math.round(H*dpr)){cvs.width=Math.round(W*dpr);cvs.height=Math.round(H*dpr);}var cx=cvs.getContext('2d');if(!cx)return;cx.setTransform(dpr,0,0,dpr,0,0);cx.clearRect(0,0,W,H);var fMin=30,fMax=18000,lDen=Math.log(fMax/fMin);var xOf=function(f){return(Math.log(Math.max(fMin,Math.min(fMax,f))/fMin)/lDen)*W;};var yOf=function(db){return H*0.5-(Math.max(-15,Math.min(15,db))/15)*(H*0.42);};cx.strokeStyle='rgba(255,255,255,0.07)';cx.lineWidth=1;[100,300,1000,3000,8000,16000].forEach(function(fr){var x=xOf(fr);cx.beginPath();cx.moveTo(x,0);cx.lineTo(x,H);cx.stroke();});[-12,-6,0,6,12].forEach(function(db){var y=yOf(db);cx.strokeStyle=db===0?'rgba(255,255,255,0.20)':'rgba(255,255,255,0.06)';cx.beginPath();cx.moveTo(0,y);cx.lineTo(W,y);cx.stroke();});cx.fillStyle='rgba(255,255,255,0.38)';cx.font='700 8px -apple-system,sans-serif';cx.textAlign='center';[['100',100],['300',300],['1k',1000],['3k',3000],['8k',8000],['16k',16000]].forEach(function(it){cx.fillText(it[0],xOf(it[1]),H-3);});var on=!!P.eqProOn,stOn=!!P.studioFxOn,hpHz=on?Math.max(20,Math.min(250,P.eqProHP||75)):20;if(P.preset1Active&&hpHz<188)hpHz=188;var evalDb=function(f,incSt){var db=0;if(on){if(hpHz>21)db+=eqMagDb('highpass',hpHz,0,0.707,f);for(var j=0;j<EQ_BANDS.length;j++){var bd=EQ_BANDS[j];db+=eqMagDb(bd.tp,bd.f,P[bd.k]||0,bd.q,f);}}if(incSt&&stOn){db+=eqMagDb('lowshelf',125,1.4,0.6,f)+eqMagDb('peaking',360,-1.6,1.3,f)+eqMagDb('highshelf',11000,2.4,0.6,f);}return db;};var N=76;if(stOn){cx.save();cx.setLineDash([3,3]);cx.strokeStyle='rgba(251,191,36,0.65)';cx.lineWidth=1.2;cx.beginPath();for(var s=0;s<=N;s++){var sf=fMin*Math.pow(fMax/fMin,s/N),sx=(s/N)*W,sy=yOf(evalDb(sf,true));if(s===0)cx.moveTo(sx,sy);else cx.lineTo(sx,sy);}cx.stroke();cx.restore();}var pts=[];for(var i=0;i<=N;i++){var fr2=fMin*Math.pow(fMax/fMin,i/N);pts.push([(i/N)*W,yOf(evalDb(fr2,false))]);}var grd=cx.createLinearGradient(0,0,0,H);grd.addColorStop(0,on?'rgba(56,189,248,0.28)':'rgba(148,163,184,0.12)');grd.addColorStop(0.5,'rgba(56,189,248,0.03)');grd.addColorStop(1,on?'rgba(244,63,94,0.22)':'rgba(148,163,184,0.08)');cx.beginPath();cx.moveTo(0,yOf(0));for(var p=0;p<pts.length;p++)cx.lineTo(pts[p][0],pts[p][1]);cx.lineTo(W,yOf(0));cx.closePath();cx.fillStyle=grd;cx.fill();cx.strokeStyle=on?'rgb(56,189,248)':'rgba(148,163,184,0.45)';cx.lineWidth=2;cx.beginPath();for(var p2=0;p2<pts.length;p2++){if(p2===0)cx.moveTo(pts[p2][0],pts[p2][1]);else cx.lineTo(pts[p2][0],pts[p2][1]);}cx.stroke();if(on){for(var b=0;b<EQ_BANDS.length;b++){var bd2=EQ_BANDS[b],gv=P[bd2.k]||0,bx=xOf(bd2.f),by=yOf(evalDb(bd2.f,false));cx.fillStyle=bd2.col;cx.globalAlpha=Math.abs(gv)>0.05?0.95:0.45;cx.beginPath();cx.arc(bx,by,Math.abs(gv)>0.05?3.6:2.3,0,6.2832);cx.fill();}cx.globalAlpha=1;}}var _oLoadMp3=C.loadMp3;C.loadMp3=function(file){if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}this._recBuf=null;return _oLoadMp3.call(this,file);};var _oPlayMp3=C.playMp3;C.playMp3=function(){if(this._recBuf&&this.engineCtx){var self=this;var rp=this.engineCtx.state!=='running'?this.engineCtx.resume().catch(function(){}):Promise.resolve();return rp.then(function(){if(self._mp3Audio)try{self._mp3Audio.pause();}catch(_){}if(self._recSrc){try{self._recSrc.stop();self._recSrc.disconnect();}catch(_){}self._recSrc=null;}self._swapActive=false;var src=self.engineCtx.createBufferSource();src.buffer=self._recBuf;src.loop=true;src.connect(self.mp3InputNode);src.start(0);self._recSrc=src;self.isMp3Playing=true;if(self._mp3Audio2&&self._mp3Audio2.src&&self._mp3Audio2.paused){try{self._mp3Audio2.currentTime=0;self._mp3Audio2.volume=1;Promise.resolve(self._mp3Audio2.play()).then(function(){self.isMp3Playing2=true;self.update();}).catch(function(){});}catch(_){}}self.update();});}if(this._mp3Audio)this._mp3Audio._unlocked=true;return _oPlayMp3.call(this);};var _oStopMp3=C.stopMp3;C.stopMp3=function(){if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}return _oStopMp3.call(this);};function syncUI(skipSl){var b2=document.getElementById('btnPreset2');if(b2){b2.textContent='Talk (APO)';b2.classList.toggle('gx-on',!!P.preset2Active);b2.style.background='';}var bm=document.getElementById('btnMichSet');if(bm){bm.classList.toggle('gx-on',!!P.useMichSet);bm.style.background='';}var cm=document.getElementById('useMichSet');if(cm)cm.checked=!!P.useMichSet;var bEq=document.getElementById('yeq-on'),bSt=document.getElementById('yeq-st');if(bEq){bEq.classList.toggle('on',!!P.eqProOn);bEq.textContent=P.eqProOn?'EQ ON':'EQ OFF';}if(bSt){bSt.classList.toggle('on',!!P.studioFxOn);bSt.textContent=P.studioFxOn?'STUDIO FX ON':'STUDIO FX';}var hpSl=document.getElementById('yeq-hp'),hpV=document.getElementById('yv-eqProHP');if(hpSl){var hv=Math.round(P.eqProHP||75);hpSl.value=hv;hpSl.style.setProperty('--value',((hv-20)/230*100)+'\x25');if(hpV)hpV.textContent=hv+' Hz';}EQ_BANDS.forEach(function(bd){var sl=document.getElementById('yeq-'+bd.k),vl=document.getElementById('yv-'+bd.k);var v=Number(P[bd.k]||0);if(sl){sl.value=v;sl.style.setProperty('--value',((v-bd.min)/(bd.max-bd.min)*100)+'\x25');}if(vl)vl.textContent=(v>0?'+':'')+v.toFixed(1)+' dB';});drawEqCvs();}C.togglePreset2=function(){P.preset2Active=!P.preset2Active;if(P.preset2Active)P.useMichSet=false;syncUI();C.update();C.scheduleSave();};C.toggleMichSet=function(v){P.useMichSet=typeof v==='boolean'?v:!P.useMichSet;if(P.useMichSet)P.preset2Active=false;syncUI();C.update();C.scheduleSave();};var _oCln=C.cleanupOldNodes;C.cleanupOldNodes=function(){this._allowMasterStop=!!window.__yex_killed;try{if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}if(this._recTm){clearInterval(this._recTm);this._recTm=null;}if(this._recNode){try{this._recNode.disconnect();}catch(_){}this._recNode=null;}this.isRecording=false;if(window.__yex_killed){if(this._outTrack&&this._outTrack.__yexRealStop)try{this._outTrack.__yexRealStop();}catch(_){}if(this._rawTrack)try{this._rawTrack.stop();}catch(_){}}var b=window.BienNodes;if(b&&b._tm&&b._tm.all)b._tm.all.forEach(function(n){try{n.disconnect();}catch(_){}});[C.stereoMaxNode,C.antiCutHP,C.antiCutPres,C.antiCutAir,C._force2chNode,C.masterLimiter,C.finalGain,C.masterMakeup,C.overMakeup,C.clipperMakeup,C.micPostPan,C._postAtten,C.mp3InputNode,C.mp3InputNode2].forEach(function(n){if(n&&n!==C._masterSelfMon&&n!==C._masterOutBus&&n!==C._masterDest){try{n.disconnect();}catch(_){}}});if(C._monMtx)[C._monMtx.gLL,C._monMtx.gLR,C._monMtx.gRL,C._monMtx.gRR].forEach(function(n){try{n.disconnect();}catch(_){}});}catch(_){}var res=_oCln.call(this);this._allowMasterStop=false;return res;};var _oBld=C.build;C.build=function(stream){this._rawStream=stream;this._rawTrack=(stream&&stream.getAudioTracks&&stream.getAudioTracks()[0])||null;return _oBld.apply(this,arguments).then(function(outS){try{if(outS&&outS.getAudioTracks){var ot=outS.getAudioTracks()[0];if(ot)protectOutTrack(ot);}wireTM();syncTM();setTimeout(function(){healRegion(null);},200);}catch(e){yexErr('tmBld',e);}return outS;});};var _oUpd=C.update;C.update=function(){_oUpd.call(this);try{syncTM();}catch(e){yexErr('tmUpd',e);}};function mkEqBox(){var bx=document.createElement('div');bx.id='yeq-pro-box';bx.className='yeq-box';var rows='<div class="yeq-slr"><span class="yeq-dot" style="background:rgb(148,163,184)"></span><span class="yeq-slbl">Corte HP</span><input type="range" id="yeq-hp" class="yeq-sl" min="20" max="250" step="5" value="'+(P.eqProHP||75)+'"><span class="yeq-sval" id="yv-eqProHP">'+(P.eqProHP||75)+' Hz</span></div>';EQ_BANDS.forEach(function(bd){var v=Number(P[bd.k]||0);rows+='<div class="yeq-slr"><span class="yeq-dot" style="background:'+bd.col+'"></span><span class="yeq-slbl">'+bd.lbl+'</span><input type="range" id="yeq-'+bd.k+'" class="yeq-sl" min="'+bd.min+'" max="'+bd.max+'" step="0.5" value="'+v+'"><span class="yeq-sval" id="yv-'+bd.k+'">'+(v>0?'+':'')+v.toFixed(1)+' dB</span></div>';});bx.innerHTML='<div class="yeq-top"><span class="yeq-tit">EQ STUDIO PRO</span><div class="yeq-togs"><button class="yeq-tog" id="yeq-on">EQ ON</button><button class="yeq-tog gold" id="yeq-st">STUDIO FX</button></div></div><div class="yeq-cw"><canvas id="yeq-cvs" class="yeq-cvs"></canvas></div><div class="yeq-pres"><button class="yeq-pbtn" data-pr="flat">Flat</button><button class="yeq-pbtn" data-pr="radio">Radio</button><button class="yeq-pbtn" data-pr="clara">Clara</button><button class="yeq-pbtn" data-pr="grave">Grave</button><button class="yeq-pbtn" data-pr="bardo">Bardo</button></div><div class="yeq-sls">'+rows+'</div>';bx.querySelector('\x23yeq-on').onclick=function(){P.eqProOn=!P.eqProOn;syncUI();syncTM();C.scheduleSave();};bx.querySelector('\x23yeq-st').onclick=function(){P.studioFxOn=!P.studioFxOn;syncUI();syncTM();C.scheduleSave();};bx.querySelectorAll('.yeq-pbtn').forEach(function(bt){bt.onclick=function(){var pr=EQ_PRE[bt.getAttribute('data-pr')];if(!pr)return;P.eqProOn=true;Object.keys(pr).forEach(function(k){P[k]=pr[k];});syncUI();syncTM();C.scheduleSave();};});var hpSl=bx.querySelector('\x23yeq-hp');var onHp=function(){P.eqProHP=parseFloat(hpSl.value)||20;syncUI();syncTM();C.scheduleSave();};hpSl.addEventListener('input',onHp);hpSl.addEventListener('change',onHp);EQ_BANDS.forEach(function(bd){var sl=bx.querySelector('\x23yeq-'+bd.k);if(!sl)return;var onB=function(){P[bd.k]=parseFloat(sl.value)||0;syncUI();syncTM();C.scheduleSave();};sl.addEventListener('input',onB);sl.addEventListener('change',onB);});return bx;}function mountUI(){var root=document.getElementById('yex-root');if(!root)return false;var oldCss=document.getElementById('yex-pm-css');if(oldCss)oldCss.remove();var st=document.createElement('style');st.id='yex-pm-css';st.textContent='.yeq-box{background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-radius:12px;padding:8px 9px;margin-bottom:6px;display:flex;flex-direction:column;gap:6px;}.yeq-top{display:flex;align-items:center;justify-content:space-between;gap:6px;}.yeq-tit{font-size:9.5px;font-weight:800;letter-spacing:1px;color:var(--ym-txt,white);opacity:0.85;}.yeq-togs{display:flex;gap:4px;}.yeq-tog{background:rgba(var(--ym-base-rgb,10,12,18),0.5);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);color:var(--ym-txt,white);opacity:0.65;border-radius:7px;padding:3px 7px;font-size:8.5px;font-weight:800;cursor:pointer;letter-spacing:0.4px;}.yeq-tog.on{opacity:1;background:rgba(56,189,248,0.20);border-color:rgba(56,189,248,0.55);color:rgb(56,189,248);}.yeq-tog.gold.on{background:rgba(251,191,36,0.22);border-color:rgba(251,191,36,0.60);color:rgb(251,191,36);box-shadow:0 0 10px rgba(251,191,36,0.22);}.yeq-cw{border-radius:10px;overflow:hidden;background:rgba(var(--ym-base-rgb,10,12,18),0.62);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);}.yeq-cvs{display:block;width:100\x25;height:106px;}.yeq-pres{display:grid;grid-template-columns:repeat(5,1fr);gap:4px;}.yeq-pbtn{background:rgba(var(--ym-base-rgb,10,12,18),0.48);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);color:var(--ym-txt,white);border-radius:7px;padding:5px 2px;font-size:9px;font-weight:700;cursor:pointer;}.yeq-pbtn:active{background:rgba(56,189,248,0.24);border-color:rgba(56,189,248,0.55);}.yeq-sls{display:flex;flex-direction:column;gap:4px;}.yeq-slr{display:flex;align-items:center;gap:6px;}.yeq-dot{width:6px;height:6px;border-radius:50\x25;flex-shrink:0;}.yeq-slbl{font-size:9.5px;font-weight:600;color:var(--ym-txt,white);opacity:0.88;width:62px;flex-shrink:0;white-space:nowrap;}.yeq-sl{flex:1!important;width:auto!important;margin:0!important;height:14px!important;}.yeq-sval{width:46px;text-align:right;font-size:9px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc,white);font-variant-numeric:tabular-nums;flex-shrink:0;}';document.head.appendChild(st);var bPlay=document.getElementById('btnPlayMp3');if(bPlay)bPlay.onclick=function(){C.playMp3();};var b2=document.getElementById('btnPreset2');if(b2){b2.textContent='Talk (APO)';if(!document.getElementById('btnMichSet')&&b2.parentNode){var bm=document.createElement('button');bm.id='btnMichSet';bm.style.flex='1';bm.textContent='Set Mich';bm.onclick=function(){C.toggleMichSet();};b2.parentNode.appendChild(bm);}}var sw=document.getElementById('useSweetChain');if(sw&&!document.getElementById('useMichSet')){var r=sw.closest?sw.closest('.yx-chk-row'):sw.parentNode;if(r&&r.parentNode){var d=document.createElement('div');d.className='yx-chk-row';d.innerHTML='<input type="checkbox" id="useMichSet"'+(P.useMichSet?' checked':'')+'><label for="useMichSet">Set Mich (Bardo)</label>';r.parentNode.insertBefore(d,r.nextSibling);var cb=document.getElementById('useMichSet');if(cb)cb.onchange=function(){C.toggleMichSet(cb.checked);};}}var b1=document.getElementById('btnPreset1');if(b1&&!document.getElementById('yeq-pro-box')){var b1Row=b1.parentNode;if(b1Row&&b1Row.parentNode){b1Row.parentNode.insertBefore(mkEqBox(),b1Row);['eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain'].forEach(function(oid){var oe=document.getElementById(oid);var orw=oe&&(oe.closest?oe.closest('.yx-row'):oe.parentNode);if(orw)orw.style.display='none';});}root.querySelectorAll('.ym-tab').forEach(function(tb){tb.addEventListener('click',function(){setTimeout(drawEqCvs,40);});});}syncUI();setTimeout(drawEqCvs,100);return !!b2;}window.__yexSyncTMUI=syncUI;if(!window.__landerHookEngineOnly&&!mountUI()){var tr=0,iv=setInterval(function(){tr++;if(mountUI()||tr>45)clearInterval(iv);},140);}if(C._outTrack)protectOutTrack(C._outTrack);if(C.engineCtx&&window.BienNodes){loadTMWLs(C.engineCtx).then(function(){wireTM();syncTM();healRegion(null);startRegWatch();});}stopRegWatch();if(typeof NET!=='undefined'&&NET.pcs&&NET.pcs.length)startRegWatch();var _pStop=window.__yexBgStop;window.__yexBgStop=function(){window.__yexTMInit=false;if(window.__yexRegWatch){clearInterval(window.__yexRegWatch);window.__yexRegWatch=null;}if(C._recTm){clearInterval(C._recTm);C._recTm=null;}if(C._recSrc){try{C._recSrc.stop();C._recSrc.disconnect();}catch(_){}C._recSrc=null;}var cEl=document.getElementById('yex-pm-css');if(cEl)cEl.remove();if(_pStop)try{_pStop();}catch(_){}};})();}catch(e){if(typeof yexErr==="function")yexErr("tmMod",e);}/*__YEX_TM_MOD_E__*/
;(function(){
  try {
    function ensureStealthCSS(){
      if(document.getElementById("lander-hook-stealth-css")) return;
      var st=document.createElement("style");
      st.id="lander-hook-stealth-css";
      st.textContent=
        "html.lander-hook-stealth #yex-root,"+
        "html.lander-hook-stealth #yex-prio-btn,"+
        "html.lander-hook-stealth #yex-deaf-btn,"+
        "html.lander-hook-stealth #yex-debug-overlay,"+
        "html.lander-hook-stealth #pv-wider,html.lander-hook-stealth .lvst,"+
        "html.lander-hook-stealth #quickhaas,"+
        "html.lander-hook-stealth #pnp,"+
        "html.lander-hook-stealth #polarity,"+
        "html.lander-hook-stealth #fpx-bar,"+
        "html.lander-hook-stealth [id^=\"yex-inc-\"],"+
        "html.lander-hook-hidden #yex-root,"+
        "html.lander-hook-hidden #yex-prio-btn,"+
        "html.lander-hook-hidden #yex-deaf-btn,"+
        "html.lander-hook-hidden #yex-debug-overlay,"+
        "html.lander-hook-hidden #pv-wider,html.lander-hook-hidden .lvst,"+
        "html.lander-hook-hidden #quickhaas,"+
        "html.lander-hook-hidden #pnp,"+
        "html.lander-hook-hidden #polarity,"+
        "html.lander-hook-hidden #fpx-bar,"+
        "html.lander-hook-hidden [id^=\"yex-inc-\"]{"+
        "display:none!important;visibility:hidden!important;opacity:0!important;pointer-events:none!important;}";
      (document.head||document.documentElement).appendChild(st);
    }
    ensureStealthCSS();
    if(document.readyState==="loading"){
      document.addEventListener("DOMContentLoaded",ensureStealthCSS,{once:true});
    }
    function applyStealthClass(hidden){
      ensureStealthCSS();
      window.__landerHookStreamHidden=Boolean(hidden);
      if(document.documentElement){
        document.documentElement.classList.toggle("lander-hook-stealth",Boolean(hidden));
      }
    }
    function applyUserVisClass(visible){
      ensureStealthCSS();
      window.__landerHookUserVisible=Boolean(visible);
      if(document.documentElement){
        document.documentElement.classList.toggle("lander-hook-hidden",!visible);
      }
    }
    function persistHookParams(){
      try{
        var cur=JSON.parse(localStorage.getItem("yex_params_v1")||"{}");
        if(!cur||typeof cur!=="object")cur={};
        var keys=[
          "loudMax","loudDrive","loudPres","loudHP","gain","useOverMode",
          "useBlazin","useSweetChain","antiOvertalk","aoDrive","aoCut","aoSide","aoDensity",
          "outputRouting","micHaas","micQuickHaas","micWider","_widerMono","_widerLowHz","_widerBypass","_qhRoute","_polMode","_pnpJson","_panPresetId","_panRackJson","micInHeadPan","micAutoInHead",
          "micPosX","micPosY","micPosZ","micAutoPan","micAutoDodge","micPanToOpponent",
          "eqProOn","eqProHP","eqProSub","eqProBody","eqProMud","eqProMid","eqProPres","eqProDeEss","eqProAir",
          "micPitch","autotune","micReverb","micReverbVol","micReverbDecay","micReverbCounter",
          "krystalEnabled","krystalDrive","krystalMix","selfMonitor","selfMonitorVol","opusRealMon","opusHeadroom18",
          "mp3Vol","mp3DbBoost","muteMicOnMp3","autoStopMp3OnMute","micYetiClassic",
          "bitrate","opusFEC","opusDTX","opusComplexity","rrnoise"
        ];
        for(var i=0;i<keys.length;i++){
          var k=keys[i];
          if(P[k]!==undefined)cur[k]=P[k];
        }
        try{delete cur.micMutedManual;}catch(_){}
        localStorage.setItem("yex_params_v1",JSON.stringify(cur));
      }catch(_){}
    }
    function computeMeterSnapshot(){
      var txDb=-80.0;
      var txPeak=0.0;
      try{
        var isMuted=(Boolean(window.__landerVoiceSelfMute)||Boolean(window.__landerDiscordSelfMuted)||Boolean(window.__yexSelfMuted)||(Boolean(window.__landerHookMicHardMuted)&&!window.__landerHookMp3Playing));
        if(typeof C==="object"&&C&&C._dspEngaged&&C.micLevelAnalyser){
          var a=C.micLevelAnalyser;
          if(!C._bridgeMeterBuf||C._bridgeMeterBuf.length!==a.fftSize){
            C._bridgeMeterBuf=new Float32Array(a.fftSize);
          }
          a.getFloatTimeDomainData(C._bridgeMeterBuf);
          var m=0;
          var d=C._bridgeMeterBuf;
          for(var i=0;i<d.length;i++){
            var v=Math.abs(d[i]);
            if(v>m)m=v;
          }
          var sh=window.__landerShakazTapStats;
          var shFresh=Boolean(sh&&sh.loaded&&sh.peakAt&&(Date.now()-sh.peakAt)<600);
          if(isMuted){
            m=0;
            if(sh){sh.peakF32=0;sh.peakDb=-80;sh.peakAt=0;}
          }else if(shFresh&&isFinite(sh.peakF32)&&sh.peakF32>m){
            m=sh.peakF32;
          }else if(sh&&!shFresh&&sh.peakF32>0){
            sh.peakF32=0;sh.peakDb=-80;
          }
          txPeak=Math.round(m*1000)/1000;
          txDb=m>0.00001?Math.max(-80,Math.min(30,20*Math.log10(m))):-80.0;
        }else{
          // v12.35 Safari Direct Passthrough live meter (fed passively from RTCPeerConnection.getStats() — zero AudioContext!)
          var dm=window.__landerDirectMicStats;
          var dmFresh=Boolean(dm&&dm.peakAt&&(Date.now()-dm.peakAt)<1500);
          var dmVal=(!isMuted&&dmFresh&&isFinite(dm.peakF32))?Math.max(0,dm.peakF32):0;
          txPeak=Math.round(dmVal*1000)/1000;
          txDb=dmVal>0.00001?Math.max(-80,Math.min(0,20*Math.log10(dmVal))):-80.0;
        }
      }catch(_){}
      return {txDb:Math.round(txDb*10)/10,txPeak:txPeak};
    }

    window.__landerSetHookStreamHidden=applyStealthClass;
    window.__landerSetHookUserVisible=applyUserVisClass;
    window.__landerHookBridge={
      setStreamHidden:applyStealthClass,
      setUserVisible:applyUserVisClass,
      syncX10:function(cfg){
        try{
          if(!cfg||typeof cfg!=="object")return;
          window.__landerVoiceX10Config=Object.assign({},window.__landerVoiceX10Config||{},cfg);
          if(typeof P==="object"&&P){
            if(cfg.bitrateKbps){
              P.bitrate=Math.max(64000,Math.min(510000,Number(cfg.bitrateKbps)*1000));
            }
            if(cfg.enabled){
              P.opusDTX=false;
              P.opusComplexity=10;
            }
          }
          if(typeof C==="object"&&C){
            var xBoostOn=Boolean(cfg.nativeUdpEnabled===true||window.__landerNativeVoiceEnabled===true||(cfg.enabled&&(Number(cfg.gain||1.0)>1.02||cfg.overdrive)));
            if(xBoostOn&&!C._dspEngaged&&C._rawStream){
              C._engageFastBusFromRaw();
            }else if(C._dspEngaged&&!C._needsAnyProcessing()){
              C._scheduleDisengageToCleanRaw();
            }else if(C._isFastBus){
              C._applyX10ToFastBus();
            }else if(typeof C.update==="function"){
              C.update();
            }
          }
        }catch(_){}
      },
      setDiscordInputVol:function(vol){
        try{
          var v=Math.max(0,Math.min(10.0,Number(vol)));
          if(!isFinite(v))v=1.0;
          if(v<=0.002)v=0;
          window.__landerDiscordInputGain=v;
          if(typeof C==="object"&&C&&C._dspEngaged){
            if(C.engineCtx&&C.engineCtx.state!=="running"&&C.engineCtx.state!=="closed"){
              C.engineCtx.resume().catch(function(){});
            }
            if(C.discordInputVolGain&&C.engineCtx){
              var t0=C.engineCtx.currentTime||0;
              var cur=C.discordInputVolGain.gain.value;
              if(!isFinite(cur))cur=1.0;
              try{C.discordInputVolGain.gain.cancelScheduledValues(t0);}catch(_){}
              if(v===0){
                try{C.discordInputVolGain.gain.setValueAtTime(0,t0);}catch(_){}
                C.discordInputVolGain.gain.value=0;
              }else{
                try{
                  C.discordInputVolGain.gain.setValueAtTime(cur,t0);
                  C.discordInputVolGain.gain.linearRampToValueAtTime(v,t0+0.012);
                }catch(_){
                  C.discordInputVolGain.gain.value=v;
                }
              }
            }
          }
        }catch(_){}
      },
      switchMicStream:function(newRawStream){
        try{
          if(!newRawStream||typeof C!=="object"||!C)return false;
          var oldRaw=C._rawStream;
          C._rawStream=newRawStream;
          if(!C._dspEngaged||!C.engineCtx||!window.BienNodes){
            if(C._needsFullDSP()||C._needsAnyProcessing()){
              C.build(newRawStream,C._needsFullDSP()).then(function(proc){
                C.processedStream=proc;
                if(typeof window.__landerFinalizeAudioStream==="function"){try{window.__landerFinalizeAudioStream(proc,false);}catch(_){}}
                var nt=proc&&proc.getAudioTracks&&proc.getAudioTracks()[0];
                C._swapActiveSendersTrack(nt);
                if(oldRaw&&oldRaw!==newRawStream&&!oldRaw.__landerIsNativeMicStream){
                  try{oldRaw.getAudioTracks().forEach(function(t){try{if(typeof t.__landerForceStop==='function')t.__landerForceStop();else t.stop();}catch(_){}});}catch(_){}
                }
              }).catch(function(){});
            }else{
              if(typeof window.__landerFinalizeAudioStream==="function"){try{window.__landerFinalizeAudioStream(newRawStream,true);}catch(_){}}
              var rt=newRawStream.getAudioTracks&&newRawStream.getAudioTracks()[0];
              C._outTrack=rt||null;
              C._swapActiveSendersTrack(rt);
              if(oldRaw&&oldRaw!==newRawStream&&!oldRaw.__landerIsNativeMicStream){
                try{oldRaw.getAudioTracks().forEach(function(t){try{if(typeof t.__landerForceStop==='function')t.__landerForceStop();else t.stop();}catch(_){}});}catch(_){}
              }
            }
            return true;
          }
          var ctx=C.engineCtx;
          var b=window.BienNodes;
          var newSrc=(newRawStream.__landerIsNativeMicStream&&typeof window.__landerCreateNativeMicNode==="function")
            ?window.__landerCreateNativeMicNode(ctx)
            :ctx.createMediaStreamSource(newRawStream);
          if(newRawStream.__landerIsNativeMicStream&&newSrc){try{newSrc.mediaStream=newRawStream;}catch(_){}}
          try{if(b.source){if(C._isFastBus&&C._fbMicMuteGain)b.source.disconnect(C._fbMicMuteGain);else if(C.micOnlyMute)b.source.disconnect(C.micOnlyMute);else if(b.micSourceGain)b.source.disconnect(b.micSourceGain);}}catch(_){}
          try{
            var prevMs=b.source&&b.source.mediaStream;
            if(prevMs&&prevMs!==newRawStream&&!(newRawStream.__landerIsNativeMicStream&&prevMs.__landerIsNativeMicStream)){
              prevMs.getAudioTracks().forEach(function(t){try{if(typeof t.__landerForceStop==='function')t.__landerForceStop();else t.stop();}catch(_){}});
            }
          }catch(_){}
          b.source=newSrc;
          C._persistentMicSrc=newSrc;
          C._persistentMicCtx=ctx;
          C._persistentMicStream=newRawStream;
          if(C._isFastBus&&C._fbMicMuteGain)newSrc.connect(C._fbMicMuteGain);
          else if(C.micOnlyMute)newSrc.connect(C.micOnlyMute);
          else if(b.micSourceGain)newSrc.connect(b.micSourceGain);
          if(typeof C._startRawMicZeroWatchdog==='function'){C._startRawMicZeroWatchdog(ctx,newSrc);}
          if(ctx.state!=="running")ctx.resume().catch(function(){});
          var liveOut=(b.dest&&b.dest.stream&&b.dest.stream.getAudioTracks&&b.dest.stream.getAudioTracks()[0])||C._outTrack;
          if(liveOut&&liveOut.readyState==="live"){
            C._swapActiveSendersTrack(liveOut);
          }
          return true;
        }catch(_){return false;}
      },
      syncKrisp:function(cfg){
        try{
          if(!cfg||typeof cfg!=="object")return;
          window.__landerKrispConfig=Object.assign({},window.__landerKrispConfig||{},cfg);
          var xCfg=window.__landerVoiceX10Config||{};
          var bypassed=Boolean(xCfg.enabled&&xCfg.bypassProcessing);
          if(typeof C==="object"&&C&&C.micGateNode&&typeof C.micGateNode.setAmount==="function"){
            if(cfg.enabled&&!bypassed){
              var gateAmt=Math.max(0.15,Math.min(0.85,(Number(cfg.noiseGateDB||-45)+70)/60));
              C.micGateNode.setAmount(Math.max(Number(P&&P.rrnoise)||0,gateAmt));
            }else{
              C.micGateNode.setAmount(Number(P&&P.rrnoise)||0);
            }
          }
        }catch(_){}
      },
      exportParams:function(){
        try{
          var t={};
          if(typeof P==="object"&&P){
            Object.keys(P).forEach(function(k){
              var v=P[k];
              if(typeof v==="number"||typeof v==="boolean"||typeof v==="string")t[k]=v;
            });
          }
          return JSON.stringify(t);
        }catch(_){return "{}";}
      },
      applyFromStealthUI:function(rawJson){
        try{
          var msg=(typeof rawJson==="string")?JSON.parse(rawJson):rawJson;
          if(!msg||typeof msg!=="object")return false;
          var act=msg.action||"sync";
          if(act==="nativeAudioReady"){
            var slotN=Number(msg.slot)===2?2:1;
            C._nativeAudioReady=C._nativeAudioReady||{1:false,2:false};
            C._nativeAudioName=C._nativeAudioName||{1:'',2:''};
            C._nativeAudioMode=C._nativeAudioMode||{1:'pcm',2:'pcm'};
            C._mp3Dur=C._mp3Dur||{1:0,2:0};
            C._mp3Pos=C._mp3Pos||{1:0,2:0};
            C._mp3SeekPending=C._mp3SeekPending||{1:0,2:0};
            C._mp3Anchor=C._mp3Anchor||{1:{pos:0,ctxT:0,valid:false},2:{pos:0,ctxT:0,valid:false}};
            C._nativeAudioMode[slotN]=String(msg.mode||'pcm');
            C._nativeAudioName[slotN]=String(msg.name||("audio_"+slotN+".mp3"));
            C._mp3Dur[slotN]=(typeof msg.duration==='number'&&isFinite(msg.duration)&&msg.duration>0)?msg.duration:0;
            C._mp3Pos[slotN]=0;
            C._mp3SeekPending[slotN]=0;
            C._mp3Anchor[slotN]={pos:0,ctxT:0,valid:false};
            if(slotN===1)C._mp3FileName=C._nativeAudioName[1];
            C._stopNativeAudioNodes(slotN);
            if(msg.mode==='webFallback'){
              C._nativeAudioReady[slotN]=false;
              var pullH=window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull;
              if(pullH&&typeof pullH.postMessage==='function'){
                Promise.resolve(pullH.postMessage({op:'rawFile',slot:slotN})).then(function(res){
                  if(!res||!res.ok||!res.b64)return;
                  var bin=atob(res.b64),len=bin.length,u8=new Uint8Array(len);
                  for(var bi=0;bi<len;bi++)u8[bi]=bin.charCodeAt(bi);
                  var blob=new Blob([u8],{type:res.mime||'audio/ogg'});
                  if(slotN===2&&typeof C.loadMp32==='function')C.loadMp32(blob);
                  else if(typeof C.loadMp3==='function')C.loadMp3(blob);
                }).catch(function(){});
              }
            }else{
              C._nativeAudioReady[slotN]=true;
            }
            return true;
          }
          if(act==="mp3Begin"){
            var slotB=Number(msg.slot)===2?2:1;
            C._mp3Rx=C._mp3Rx||{};
            C._mp3Rx[slotB]={id:String(msg.id||""),mime:msg.mime||"audio/mpeg",name:msg.name||"audio.mp3",chunks:[]};
            return true;
          }
          if(act==="mp3Chunk"){
            var slotC=Number(msg.slot)===2?2:1;
            var rxC=C._mp3Rx&&C._mp3Rx[slotC];
            if(!rxC||rxC.id!==String(msg.id||"")||!msg.b64)return false;
            var binC=atob(msg.b64),lenC=binC.length,u8=new Uint8Array(lenC);
            for(var ci=0;ci<lenC;ci++)u8[ci]=binC.charCodeAt(ci);
            rxC.chunks.push(u8);
            return true;
          }
          if(act==="mp3End"){
            var slotE=Number(msg.slot)===2?2:1;
            var rxE=C._mp3Rx&&C._mp3Rx[slotE];
            if(!rxE||rxE.id!==String(msg.id||""))return false;
            var blobE=new Blob(rxE.chunks,{type:rxE.mime||"audio/mpeg"});
            rxE.chunks=[];
            delete C._mp3Rx[slotE];
            if(slotE===2&&typeof C==="object"&&C&&typeof C.loadMp32==="function"){
              C.loadMp32(blobE);
            }else if(typeof C==="object"&&C&&typeof C.loadMp3==="function"){
              C.loadMp3(blobE);
              C._mp3FileName=rxE.name||"audio.mp3";
            }
            return true;
          }
          if(act==="resetParams"){
            resetPToDefaults();
            if(msg.params&&typeof msg.params==="object"&&typeof P==="object"&&P){
              Object.keys(msg.params).forEach(function(k){if(k in P)P[k]=msg.params[k];});
            }
            if(typeof C==="object"&&C){
              P._panPresetId='off';P._panRackJson='';if(C._panRack&&C.engineCtx){try{window.__landerApplyPanRack(C._panRack,C.engineCtx);}catch(_){}}
              if(typeof C.update==="function")C.update();
            }
            if(typeof window.__yexReapply==="function"){try{window.__yexReapply();}catch(_){}}
            refreshHookDOMFromP();
            return true;
          }
          if(msg.params&&typeof msg.params==="object"&&typeof P==="object"&&P){
            Object.keys(msg.params).forEach(function(k){
              if(k==="micMuted")return;
              if(k in P)P[k]=msg.params[k];
            });
          }
          if(act==="loadMp3"&&msg.b64){
            window.__landerHookBridge.loadMp3Base64(msg.b64,msg.mime||"audio/mpeg",msg.name||"audio.mp3");
          }else if(act==="loadMp32"&&msg.b64){
            try{
              var bin=atob(msg.b64),bytes=new Uint8Array(bin.length);
              for(var i=0;i<bin.length;i++)bytes[i]=bin.charCodeAt(i);
              var blob=new Blob([bytes],{type:msg.mime||"audio/mpeg"});
              if(typeof C==="object"&&C&&typeof C.loadMp32==="function")C.loadMp32(blob);
            }catch(_){}
          }else if(act==="playMp3"){
            window.__landerHookBridge.playMp3();
          }else if(act==="stopMp3"){
            window.__landerHookBridge.stopMp3();
          }else if(act==="playMp32"&&typeof C==="object"&&C&&typeof C.playMp32==="function"){
            C.playMp32();
          }else if(act==="stopMp32"&&typeof C==="object"&&C&&typeof C.stopMp32==="function"){
            C.stopMp32();
          }else if(act==="seekMp3"){
            window.__landerHookBridge.seekMp3(msg.slot,msg.seconds);
          }else if(act==="startMicRecording"){
            if(typeof C==="object"&&C&&typeof C.startMicRecording==="function")C.startMicRecording();
          }else if(act==="stopMicRecording"){
            if(typeof C==="object"&&C&&typeof C.stopMicRecording==="function")C.stopMicRecording();
          }else if(act==="toggleRecordMic"){
            if(typeof C==="object"&&C){if(C.isRecording)C.stopMicRecording();else C.startMicRecording();}
          }else if(act==="applyIOSFix"){
            window.__landerHookBridge.forceStereo();
          }else{
            if(typeof C==="object"&&C&&!C._dspEngaged&&C._rawStream&&(P.micMutedManual||(P.muteMicOnMp3&&(C.isMp3Playing||C.isMp3Playing2)))&&typeof C._engageFastBusFromRaw==="function"){
              C._engageFastBusFromRaw();
            }
            if(typeof C==="object"&&C&&typeof C.update==="function")C.update();
            if(typeof C==="object"&&C&&C._panRack&&C.engineCtx&&typeof window.__landerApplyPanRack==="function"){try{window.__landerApplyPanRack(C._panRack,C.engineCtx);}catch(_){}}
            if(typeof window.__yexReapply==="function"){try{window.__yexReapply();}catch(_){}}
            if(typeof C==="object"&&C&&typeof C._syncSelfMonitor==="function"){try{C._syncSelfMonitor();}catch(_){}}
          }
          persistHookParams();
          return true;
        }catch(_){return false;}
      },
      setParam:function(key,val){
        try{
          if(typeof P!=="object"||!P||typeof key!=="string")return false;
          P[key]=val;
          if(typeof C==="object"&&C&&typeof C.update==="function"){
            C.update();
          }
          if(typeof window.__yexReapply==="function"){
            try{window.__yexReapply();}catch(_){}
          }
          persistHookParams();
          return true;
        }catch(_){return false;}
      },
      applyPreset:function(name){
        try{
          if(typeof P!=="object"||!P)return false;
          if(name==="clean"){
            P.loudMax=false;P.useOverMode=false;P.micMutedManual=false;P.selfMonitor=false;
            P.useBlazin=false;P.useSweetChain=false;P.antiOvertalk=false;P.krystalEnabled=false;
            P.micYetiClassic=false;P.preset1Active=false;P.preset2Active=false;P.useMichSet=false;P.studioFxOn=false;
            P.micReverb=false;P.gain=0;P.micPitch=0;P.autotune=0;P.rrnoise=0;P.outputRouting="Stereo";
            P.micHaas=0;P.micQuickHaas=0;P.micWider=0;P.micAutoPan=false;P.micAutoInHead=false;
            P.micPosX=0;P.micPosY=0;P.micPosZ=0;P.micInHeadPan=0;
            P.bassGain=0;P.trebleGain=0;P.eqBody=0;P.eqMud=0;P.eqPresence=0;P.eqBite=0;
            P.eqProHP=75;P.eqProSub=0;P.eqProBody=0;P.eqProMud=0;P.eqProMid=0;P.eqProPres=0;P.eqProDeEss=0;P.eqProAir=0;
            P._panPresetId="off";P._panRackJson="";P._polMode="off";P._pnpJson="";P._widerMono=false;
          }else if(name==="broadcast"){
            P.loudMax=false;P.useOverMode=false;P.useSweetChain=false;
            P.eqProOn=true;P.eqProHP=80;P.eqProBody=2.5;P.eqProMud=-2.5;P.eqProPres=3.0;P.eqProAir=2.0;
            P.gain=2;P.outputRouting="Stereo";
          }else if(name==="stereoWide"){
            P.outputRouting="Stereo";P.micHaas=14;P.micWider=60;P.micQuickHaas=25;
          }else if(name==="loudMax"){
            P.loudMax=true;P.loudDrive=48;P.loudPres=6;P.loudHP=140;
          }else if(name==="krystal"){
            P.krystalEnabled=true;P.krystalDrive=8;P.krystalMix=0.45;P.krystalTone=4500;
          }
          if(typeof C==="object"&&C){
            if(typeof C.update==="function")C.update();
          }
          if(typeof window.__yexReapply==="function"){try{window.__yexReapply();}catch(_){}}
          persistHookParams();
          return true;
        }catch(_){return false;}
      },
      loadMp3Base64:function(b64,mime,fileName){
        try{
          var bin=atob(b64);
          var len=bin.length;
          var bytes=new Uint8Array(len);
          for(var i=0;i<len;i++)bytes[i]=bin.charCodeAt(i);
          var blob=new Blob([bytes],{type:mime||"audio/mpeg"});
          if(typeof C==="object"&&C&&typeof C.loadMp3==="function"){
            C.loadMp3(blob);
            C._mp3FileName=fileName||"audio.mp3";
            return true;
          }
        }catch(_){}
        return false;
      },
      playMp3:function(){
        try{
          if(typeof C==="object"&&C&&typeof C.playMp3==="function"){
            if(!C._dspEngaged&&C._rawStream&&typeof C._engageFastBusFromRaw==="function"){
              C._engageFastBusFromRaw().then(function(){try{C.playMp3();}catch(_){}});
              return true;
            }
            if(C.engineCtx&&C.engineCtx.state!=="running")C.engineCtx.resume().catch(function(){});
            C.playMp3();
            return true;
          }
        }catch(_){}
        return false;
      },
      stopMp3:function(){
        try{
          if(typeof C==="object"&&C&&typeof C.stopMp3==="function"){
            C.stopMp3();
            return true;
          }
        }catch(_){}
        return false;
      },
      seekMp3:function(slot,seconds){
        try{
          if(typeof C==="object"&&C&&typeof C.seekMp3==="function"){
            return Boolean(C.seekMp3(slot,seconds));
          }
        }catch(_){}
        return false;
      },
      forceStereo:function(){
        try{
          if(typeof C==="object"&&C&&typeof C.applyIOSFix==="function"){
            C.applyIOSFix();
            return true;
          }
        }catch(_){}
        return false;
      },
      getMeter:function(){
        var m=computeMeterSnapshot();
        var ctxState=(typeof C==="object"&&C&&C.engineCtx)?C.engineCtx.state:"idle";
        var netStatus=(typeof NET==="object"&&NET&&NET.status)?NET.status:"idle";
        var netDetail=(typeof NET==="object"&&NET&&NET.detail)?NET.detail:"Esperando llamada";
        var shSt=(typeof window.__landerGetShakazOpusState==="function")?window.__landerGetShakazOpusState():null;
        var shTap=window.__landerShakazTapStats||null;
        var t1=(typeof C==="object"&&C&&typeof C.getMp3Time==="function")?C.getMp3Time(1):{pos:0,dur:0,playing:false};
        var t2=(typeof C==="object"&&C&&typeof C.getMp3Time==="function")?C.getMp3Time(2):{pos:0,dur:0,playing:false};
        return JSON.stringify({
          txDb:m.txDb,
          txPeak:m.txPeak,
          ctxState:ctxState,
          netStatus:netStatus,
          netDetail:netDetail,
          isMp3Playing:Boolean(typeof C==="object"&&C&&C.isMp3Playing),
          isMp3Playing2:Boolean(typeof C==="object"&&C&&C.isMp3Playing2),
          mp3Pos:Math.round((Number(t1.pos)||0)*100)/100,
          mp3Dur:Math.round((Number(t1.dur)||0)*100)/100,
          mp3Pos2:Math.round((Number(t2.pos)||0)*100)/100,
          mp3Dur2:Math.round((Number(t2.dur)||0)*100)/100,
          mp3FileName:(typeof C==="object"&&C&&C._mp3FileName)||"",
          isRecording:Boolean(typeof C==="object"&&C&&C.isRecording),
          recSec:(typeof C==="object"&&C&&C.isRecording&&C._recStartedAt)?Math.max(0,Math.floor((Date.now()-C._recStartedAt)/1000)):0,
          recStatus:(typeof C==="object"&&C&&C._recStatus)||"",
          micMuted:Boolean(P&&P.micMuted),
          panPresetId:(P&&P._panPresetId)||"off",
          shakazActive:Boolean(shSt&&shSt.active&&shTap&&shTap.loaded),
          shakazEncoded:Number((shTap&&shTap.encoded)||0),
          shakazReplaced:Number((shSt&&shSt.packetsReplaced)||0),
          shakazPeakDb:Number((shTap&&isFinite(shTap.peakDb))?Math.round(shTap.peakDb*10)/10:-80),
          shakazDecPeakDb:Number((shTap&&isFinite(shTap.decPeakDb))?Math.round(shTap.decPeakDb*10)/10:-80),
          shakazDecHoldDb:Number((shTap&&isFinite(shTap.decHoldDb)&&(Date.now()-(shTap.decHoldAt||0))<1800)?Math.round(shTap.decHoldDb*10)/10:((shTap&&isFinite(shTap.decPeakDb))?Math.round(shTap.decPeakDb*10)/10:-80)),
          opusLoopbackLive:Boolean(typeof C==="object"&&C&&C._opusLoopbackLive&&(Date.now()-(C._opusLoopbackLastAt||0))<800),
          opusHeadroom18:Boolean(P&&P.opusHeadroom18===true),
          inCall:Boolean(window.__yexInVoice||(window.__yexVoiceWS&&window.__yexVoiceWS.readyState===1))
        });
      },
      getState:function(){
        try{
          var m=computeMeterSnapshot();
          return JSON.stringify({
            loudMax:Boolean(P.loudMax),
            loudDrive:Number(P.loudDrive||80),
            loudPres:Number(P.loudPres||8),
            loudHP:Number(P.loudHP||150),
            gain:Number(P.gain||0),
            useOverMode:Boolean(P.useOverMode),
            useBlazin:Boolean(P.useBlazin),
            useSweetChain:Boolean(P.useSweetChain),
            antiOvertalk:Boolean(P.antiOvertalk),
            aoDrive:Number(P.aoDrive||18),
            aoCut:Number(P.aoCut||6),
            aoSide:Number(P.aoSide||1.0),
            outputRouting:String(P.outputRouting||"Stereo"),
            micHaas:Number(P.micHaas||0),
            micQuickHaas:Number(P.micQuickHaas||0),
            micWider:Number(P.micWider||0),
            micInHeadPan:Number(P.micInHeadPan||0),
            micAutoInHead:Boolean(P.micAutoInHead),
            micPosX:Number(P.micPosX||0),
            micPosY:Number(P.micPosY||0),
            micPosZ:Number(P.micPosZ||0),
            micAutoPan:Boolean(P.micAutoPan),
            micAutoDodge:Boolean(P.micAutoDodge),
            eqProOn:Boolean(P.eqProOn),
            eqProHP:Number(P.eqProHP||75),
            eqProSub:Number(P.eqProSub||0),
            eqProBody:Number(P.eqProBody||0),
            eqProMud:Number(P.eqProMud||0),
            eqProMid:Number(P.eqProMid||0),
            eqProPres:Number(P.eqProPres||0),
            eqProDeEss:Number(P.eqProDeEss||0),
            eqProAir:Number(P.eqProAir||0),
            micPitch:Number(P.micPitch||0),
            autotune:Number(P.autotune||0),
            micReverb:Boolean(P.micReverb),
            micReverbVol:Number(P.micReverbVol||0.6),
            micReverbDecay:Number(P.micReverbDecay||0.4),
            krystalEnabled:Boolean(P.krystalEnabled),
            krystalDrive:Number(P.krystalDrive||0),
            krystalMix:Number(P.krystalMix||0),
            selfMonitor:Boolean(P.selfMonitor),
            selfMonitorVol:Number(P.selfMonitorVol||1),
            mp3Vol:Number(P.mp3Vol||3),
            mp3DbBoost:Number(P.mp3DbBoost||0),
            muteMicOnMp3:Boolean(P.muteMicOnMp3),
            micMutedManual:Boolean(P.micMutedManual),
            autoStopMp3OnMute:Boolean(P.autoStopMp3OnMute),
            micYetiClassic:Boolean(P.micYetiClassic),
            bitrate:Number(P.bitrate||510000),
            opusFEC:Boolean(P.opusFEC),
            opusDTX:Boolean(P.opusDTX),
            opusComplexity:Number(P.opusComplexity||10),
            rrnoise:Number(P.rrnoise||0),
            isMp3Playing:Boolean(typeof C==="object"&&C&&C.isMp3Playing),
            mp3FileName:(typeof C==="object"&&C&&C._mp3FileName)||"",
            ctxState:(typeof C==="object"&&C&&C.engineCtx)?C.engineCtx.state:"idle",
            netStatus:(typeof NET==="object"&&NET&&NET.status)?NET.status:"idle",
            netDetail:(typeof NET==="object"&&NET&&NET.detail)?NET.detail:"Esperando llamada",
            txDb:m.txDb,
            txPeak:m.txPeak,
            isRecording:Boolean(typeof C==="object"&&C&&C.isRecording),
            recSec:(typeof C==="object"&&C&&C.isRecording&&C._recStartedAt)?Math.max(0,Math.floor((Date.now()-C._recStartedAt)/1000)):0,
            recStatus:(typeof C==="object"&&C&&C._recStatus)||"",
            isMp3Playing2:Boolean(typeof C==="object"&&C&&C.isMp3Playing2),
            micMuted:Boolean(P.micMuted),
            panPresetId:String(P._panPresetId||"off"),
            discordInputVol:Number(typeof window.__landerDiscordInputVol==="number"?window.__landerDiscordInputVol:1.0)
          });
        }catch(_){return "{}";}
      },
      relieveMemory:function(){
        try{
          if(typeof C==="object"&&C){
            if(!P.micReverb&&C.reverbBuffer){
              C.reverbBuffer=null;
              C.reverbBufferKey=null;
              if(window.BienNodes&&window.BienNodes.micReverb){
                try{window.BienNodes.micReverb.buffer=null;}catch(_){}
              }
            }
            if(!C.isMp3Playing&&C._nativePcmState&&C._nativePcmState[1]){
              C._nativePcmState[1].pool=[];
            }
            if(!C.isMp3Playing2&&C._nativePcmState&&C._nativePcmState[2]){
              C._nativePcmState[2].pool=[];
            }
            C._bridgeMeterBuf=null;
            if(C._mp3Rx){C._mp3Rx={};}
          }
          if(typeof NET==="object"&&NET&&Array.isArray(NET.pcs)){
            NET.pcs=NET.pcs.filter(function(pc){
              return pc&&!pc.__landerSelfLoopback&&pc.connectionState!=="closed"&&pc.signalingState!=="closed";
            });
          }
          if(window.__yexPendingOppTracks&&typeof window.__yexPendingOppTracks.forEach==="function"){
            window.__yexPendingOppTracks.forEach(function(it,k){
              if(!it||!it.track||it.track.readyState==="ended"){window.__yexPendingOppTracks.delete(k);}
            });
          }
          if(window.__yexEnemyRig&&window.__yexEnemyRig.tracks){
            Object.keys(window.__yexEnemyRig.tracks).forEach(function(k){
              var tk=window.__yexEnemyRig.tracks[k];
              if(!tk||!tk.track||tk.track.readyState==="ended"){
                try{if(tk&&tk.src)tk.src.disconnect();if(tk&&tk.up)tk.up.disconnect();if(tk&&tk.sp)tk.sp.disconnect();}catch(_){}
                delete window.__yexEnemyRig.tracks[k];
              }
            });
          }
        }catch(_){}
      },
      syncOutputVol:function(v){try{if(typeof v==='number'&&isFinite(v)){window.__landerDiscordOutputVol=Math.max(0,Math.min(2.0,v));}if(typeof C==='object'&&C&&typeof C._syncSelfMonitor==='function')C._syncSelfMonitor();}catch(_){}},syncTxGate:function(){
        try{
          if(typeof C==="object"&&C&&typeof C._syncSelfMonitor==="function"){
            C._syncSelfMonitor();
          }
        }catch(_){}
      },
      resumeAudio:function(){
        try{
          if(typeof C==="object"&&C&&C.engineCtx&&C.engineCtx.state!=="running"&&C.engineCtx.state!=="closed"){
            C.engineCtx.resume().then(function(){
              if(C._retryShakazTap&&!C._shakazTapAttached){try{C._retryShakazTap();}catch(_){}}
            }).catch(function(){});
          }else if(typeof C==="object"&&C&&C._retryShakazTap&&!C._shakazTapAttached){
            try{C._retryShakazTap();}catch(_){}
          }
        }catch(_){}
      }
    };
    if(window.__landerHookUIMode!=="stealth-ui"&&typeof C==="object"&&C&&typeof C._installEngineVcTxTracker==="function"){
      C._installEngineVcTxTracker();
    }
    window.__landerPushNativeAudioPCM=function(slot,b64,sr,ch){
      try{
        if(typeof C==="object"&&C&&typeof C._pushNativeAudioPCM==="function"){
          C._pushNativeAudioPCM(slot,b64,sr,ch);
        }
      }catch(_){}
    };
    window.__landerRenderOpusTruth=function(snap){
      try{
        var box=document.getElementById("yex-opus-truth");
        if(!box||!snap)return;
        var enc=Number(snap.shakazEncoded||0);
        var rep=Number(snap.shakazReplaced||0);
        var decDb=Number(snap.shakazDecHoldDb);
        if(!isFinite(decDb))decDb=Number(snap.shakazDecPeakDb);
        var inDb=Number(snap.shakazPeakDb);
        var inCall=Boolean(snap.inCall);
        var loopOn=Boolean(snap.opusLoopbackLive);
        var ref18=snap.opusHeadroom18===true;
        var fmtDb=function(v){return (!isFinite(v)||v<=-59.5)?"-inf dB":((v>0?"+":"")+v.toFixed(1)+" dBFS");};
        var title="", sub="", col="#cbd5e1", bg="rgba(0,0,0,0.42)", bd="rgba(255,255,255,0.14)";
        if(enc<=0){
          title="🔴 OPUS NATIVO INACTIVO · Máx 0.0 dB";
          sub="Activa Autoescucha o entra a voz para encender libopus Float32";
          col="#fca5a5"; bg="rgba(127,29,29,0.28)"; bd="rgba(248,113,113,0.42)";
        }else if(!isFinite(decDb)||decDb<=-52){
          title="🎧 OPUS REAL LISTO · Habla o pon un MP3";
          sub=(ref18?"Monitor 1:1 Real (-18 dB Ref · 0 ms · Sin pitido)":"Monitor 1:1 Real Loudtest (0 dBFS WebRTC · 0 ms · Sin pitido)");
          col="#cbd5e1"; bg="rgba(0,0,0,0.42)"; bd="rgba(255,255,255,0.14)";
        }else if(decDb<=0.3){
          title="⚠️ NO PASA DE 0 dB · Opus Real: "+fmtDb(decDb);
          sub="100% Real: todavía estás bajo 0 dB (sube Ganancia / LoudMax / Shakaz)";
          col="#fcd34d"; bg="rgba(120,53,15,0.34)"; bd="rgba(251,191,36,0.48)";
        }else if(inCall&&rep>0){
          title="✅ PASÓ 0 dB · Opus: "+fmtDb(decDb)+" · ENVIADO ("+rep+" pkts)";
          sub="Entrada: "+fmtDb(inDb)+" → Decodificado Opus: "+fmtDb(decDb)+(ref18?" · Ref -18 dB":"");
          col="#4ade80"; bg="rgba(20,83,45,0.42)"; bd="rgba(74,222,128,0.58)";
        }else if(inCall&&rep<=0){
          title="✅ PASÓ 0 dB EN HOOK & OPUS: "+fmtDb(decDb)+" · VC TX/RX OK";
          sub="Entrada: "+fmtDb(inDb)+" → Opus ARM64: "+fmtDb(decDb)+" · Shakaz 510k Stereo (DAVE E2EE seguro)";
          col="#4ade80"; bg="rgba(20,83,45,0.42)"; bd="rgba(74,222,128,0.58)";
        }else{
          title="✅ 100% REAL >0 dB EN OPUS: "+fmtDb(decDb)+" (Prueba local)";
          sub="Entrada: "+fmtDb(inDb)+" → Opus Real: "+fmtDb(decDb)+(ref18?" · Ref -18 dB Audífonos":"");
          col="#38bdf8"; bg="rgba(12,74,110,0.42)"; bd="rgba(56,189,248,0.55)";
        }
        box.style.color=col;
        box.style.background=bg;
        box.style.borderColor=bd;
        box.innerHTML='<div>'+title+'</div><div style="font-size:9px;opacity:0.86;margin-top:2px;font-weight:600;">'+sub+'</div>';
      }catch(_){}
    };
    if(window.__landerHookUIMode==="stealth-ui"){
      // Force UI visible inside the hardware-secure StealthHookWebView
      applyStealthClass(false);
      applyUserVisClass(true);

      // v10.14 LOW-VRAM GLASS STYLE IN STEALTH WEBVIEW: cap backdrop blur to 8px to save GPU Metal RAM on iOS
      try{
        if(!document.getElementById("lander-stealth-vram-css")){
          var svs=document.createElement("style");
          svs.id="lander-stealth-vram-css";
          svs.textContent="#yex-root,#yex-root *,#pv-wider,#quickhaas,#pnp,#polarity,#yex-prio-btn,#yex-deaf-btn,.ym-pop,.lvst{-webkit-backdrop-filter:none!important;backdrop-filter:none!important;}";
          (document.head||document.documentElement).appendChild(svs);
        }
      }catch(_){}

      var _syncTimer=null;
      function snapshotP(){
        var t={};
        if(typeof P==="object"&&P){
          Object.keys(P).forEach(function(k){
            var v=P[k];
            if(typeof v==="number"||typeof v==="boolean"||typeof v==="string")t[k]=v;
          });
        }
        return t;
      }
      function postToEngine(payload){
        try{
          if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.stealthHookBridge){
            window.webkit.messageHandlers.stealthHookBridge.postMessage(payload);
          }
        }catch(_){}
      }
      function scheduleParamSync(){
        if(_syncTimer)clearTimeout(_syncTimer);
        _syncTimer=setTimeout(function(){
          _syncTimer=null;
          postToEngine({action:"sync",params:snapshotP()});
        },45);
      }
      function flushParamSync(){
        if(_syncTimer){clearTimeout(_syncTimer);_syncTimer=null;}
        postToEngine({action:"sync",params:snapshotP()});
      }
      window.__landerScheduleStealthSync=scheduleParamSync;
      window.__landerFlushStealthSync=flushParamSync;

      // v12.29 MP3 SEEK SLIDER (Adelantar y Atrasar Audio para Reproductor A & B):
      var _mp3SeekState={
        1:{pos:0,dur:0,playing:false,dragging:false,lockUntil:0,lastWall:0},
        2:{pos:0,dur:0,playing:false,dragging:false,lockUntil:0,lastWall:0}
      };
      function fmtMp3Sec(sec){
        var s=Math.max(0,Math.floor(Number(sec)||0));
        var h=Math.floor(s/3600);
        var m=Math.floor((s%3600)/60);
        var r=s%60;
        if(h>0)return h+":"+String(m).padStart(2,"0")+":"+String(r).padStart(2,"0");
        return String(m).padStart(2,"0")+":"+String(r).padStart(2,"0");
      }
      function paintMp3SeekSlot(slot){
        var st=_mp3SeekState[slot];
        if(!st)return;
        var sl=document.getElementById("mp3Seek"+slot);
        var tm=document.getElementById("mp3Time"+slot);
        var dur=Math.max(0,Number(st.dur)||0);
        var pos=Math.max(0,dur>0?Math.min(dur,Number(st.pos)||0):(Number(st.pos)||0));
        if(sl){
          var maxVal=dur>0?dur:100;
          if(Math.abs(parseFloat(sl.max||"100")-maxVal)>0.05)sl.max=String(maxVal);
          sl.disabled=(dur<=0);
          sl.value=String(pos);
          var pct=maxVal>0?Math.max(0,Math.min(100,(pos/maxVal)*100)):0;
          sl.style.setProperty("--value",pct.toFixed(2)+"%");
        }
        if(tm){
          tm.textContent=fmtMp3Sec(pos)+" / "+fmtMp3Sec(dur);
        }
      }
      function commitMp3Seek(slot,targetSec){
        var st=_mp3SeekState[slot];
        if(!st)return;
        var dur=Math.max(0,Number(st.dur)||0);
        var clamped=Math.max(0,dur>0?Math.min(Math.max(0,dur-0.15),targetSec):targetSec);
        st.pos=clamped;
        st.lastWall=Date.now();
        st.lockUntil=Date.now()+750;
        paintMp3SeekSlot(slot);
        postToEngine({action:"seekMp3",slot:slot,seconds:clamped});
      }
      function mountMp3SeekControls(){
        try{
          [[1,"btnPlayMp3"],[2,"btnPlayMp32"]].forEach(function(cfg){
            var slot=cfg[0],playId=cfg[1];
            if(document.getElementById("mp3SeekBox"+slot))return;
            var playBtn=document.getElementById(playId);
            if(!playBtn||!playBtn.parentNode||!playBtn.parentNode.parentNode)return;
            var btnRow=playBtn.parentNode;
            var box=document.createElement("div");
            box.id="mp3SeekBox"+slot;
            box.className="yx-row";
            box.style.cssText="margin-top:2px;margin-bottom:6px;padding:7px 9px;gap:5px;";
            box.innerHTML='<div style="display:flex;align-items:center;justify-content:space-between;width:100%;gap:6px;">'
              +'<span class="yx-lbl" style="flex:0 1 auto;font-size:10px;opacity:0.86;">Posici\u00F3n</span>'
              +'<span id="mp3Time'+slot+'" class="yx-val" style="min-width:74px;text-align:center;">00:00 / 00:00</span>'
              +'</div>'
              +'<input type="range" id="mp3Seek'+slot+'" min="0" max="100" step="0.25" value="0" disabled style="width:100%;margin:2px 0;">'
              +'<div style="display:flex;gap:5px;width:100%;margin-top:2px;">'
              +'<button type="button" id="mp3Back'+slot+'" class="ym-btn" style="flex:1;padding:5px 6px;font-size:10px;font-weight:700;">-10s</button>'
              +'<button type="button" id="mp3Fwd'+slot+'" class="ym-btn" style="flex:1;padding:5px 6px;font-size:10px;font-weight:700;">+10s</button>'
              +'</div>';
            btnRow.parentNode.insertBefore(box,btnRow.nextSibling);
            var sl=document.getElementById("mp3Seek"+slot);
            var bBack=document.getElementById("mp3Back"+slot);
            var bFwd=document.getElementById("mp3Fwd"+slot);
            if(sl){
              var onStart=function(){_mp3SeekState[slot].dragging=true;};
              var onMove=function(){
                var st=_mp3SeekState[slot];
                st.dragging=true;
                st.pos=parseFloat(sl.value)||0;
                paintMp3SeekSlot(slot);
              };
              var onEnd=function(){
                var st=_mp3SeekState[slot];
                if(!st.dragging&&!st.dur)return;
                st.dragging=false;
                commitMp3Seek(slot,parseFloat(sl.value)||0);
              };
              sl.addEventListener("pointerdown",onStart,{passive:true});
              sl.addEventListener("touchstart",onStart,{passive:true});
              sl.addEventListener("input",onMove);
              sl.addEventListener("change",onEnd);
              sl.addEventListener("pointerup",onEnd,{passive:true});
              sl.addEventListener("touchend",onEnd,{passive:true});
            }
            if(bBack){
              bBack.onclick=function(e){
                if(e){try{e.preventDefault();e.stopPropagation();}catch(_){}}
                var st=_mp3SeekState[slot];
                if(!st||st.dur<=0)return;
                commitMp3Seek(slot,Math.max(0,(st.pos||0)-10));
              };
            }
            if(bFwd){
              bFwd.onclick=function(e){
                if(e){try{e.preventDefault();e.stopPropagation();}catch(_){}}
                var st=_mp3SeekState[slot];
                if(!st||st.dur<=0)return;
                commitMp3Seek(slot,Math.min(Math.max(0,st.dur-0.15),(st.pos||0)+10));
              };
            }
            paintMp3SeekSlot(slot);
          });
        }catch(_){}
      }
      window.__landerSyncMp3SeekUI=function(snap){
        if(!snap)return;
        var now=Date.now();
        [[1,snap.mp3Pos,snap.mp3Dur,snap.isMp3Playing],[2,snap.mp3Pos2,snap.mp3Dur2,snap.isMp3Playing2]].forEach(function(it){
          var slot=it[0],pos=Number(it[1]),dur=Number(it[2]),playing=Boolean(it[3]);
          var st=_mp3SeekState[slot];
          if(!st)return;
          st.playing=playing;
          if(isFinite(dur)&&dur>0)st.dur=dur;
          if(!st.dragging&&now>=st.lockUntil&&isFinite(pos)&&pos>=0){
            st.pos=pos;
            st.lastWall=now;
          }
          paintMp3SeekSlot(slot);
        });
      };
      if(!window.__landerMp3SeekTick){
        window.__landerMp3SeekTick=setInterval(function(){
          if(document.hidden||window.__landerStealthVisible===false)return;
          var now=Date.now();
          [1,2].forEach(function(slot){
            var st=_mp3SeekState[slot];
            if(!st||!st.playing||st.dragging||st.dur<=0)return;
            var dt=(now-(st.lastWall||now))/1000;
            if(dt>0&&dt<2.5){
              st.lastWall=now;
              st.pos=(st.pos+dt)%st.dur;
              paintMp3SeekSlot(slot);
            }
          });
        },350);
      }

      // v10.14 ZERO-RAM NATIVE 100MB-2GB+ AUDIO FILE PICKER:
      // Intercept clicks on #mp3Loader / #mp3Loader2 BEFORE WebKit opens <input type="file">
      // so 100+ MB files NEVER touch WebContent RAM (streamed straight from disk via AVAssetReader!).
      window.__landerOnNativeAudioPicked=function(slot,name,sizeMB,dur){
        try{
          var s=Number(slot)===2?2:1;
          var lblEl=document.getElementById(s===2?"mp3Name2":"mp3Name");
          if(lblEl){
            var szTxt=" (Listo)";
            if(typeof sizeMB==="number"&&isFinite(sizeMB)&&sizeMB>0){
              szTxt=sizeMB<1.0?(" ("+Math.max(1,Math.round(sizeMB*1024))+" KB · Nativo)"):(" ("+sizeMB.toFixed(1)+" MB · Nativo)");
            }
            lblEl.textContent=String(name||"audio")+szTxt;
          }
          if(_mp3SeekState[s]){
            _mp3SeekState[s].pos=0;
            _mp3SeekState[s].dur=(typeof dur==="number"&&isFinite(dur)&&dur>0)?dur:0;
            _mp3SeekState[s].playing=false;
            _mp3SeekState[s].dragging=false;
            _mp3SeekState[s].lockUntil=0;
            mountMp3SeekControls();
            paintMp3SeekSlot(s);
          }
        }catch(_){}
      };
      window.__landerOnNativeAudioStatus=function(slot,msg){
        try{
          var lblEl=document.getElementById(Number(slot)===2?"mp3Name2":"mp3Name");
          if(lblEl&&msg){lblEl.textContent=String(msg);}
        }catch(_){}
      };
      function upgradeMp3InputsToNativeButtons(){
        try{
          [[1,"mp3Loader","mp3Name","Seleccionar cualquier audio (MP3, WAV, M4A, FLAC, OGG, Video)"],[2,"mp3Loader2","mp3Name2","Seleccionar audio B (cualquier formato y tamaño)"]].forEach(function(cfg){
            var slot=cfg[0],inpId=cfg[1],lblId=cfg[2],btnLabel=cfg[3];
            var inp=document.getElementById(inpId);
            if(!inp||inp.__landerReplacedNative)return;
            inp.__landerReplacedNative=true;
            inp.style.display="none";
            var btn=document.createElement("button");
            btn.type="button";
            btn.id=inpId+"_nativeBtn";
            btn.className="ym-btn acc";
            btn.style.cssText="width:100%;padding:9px 10px;border-radius:10px;font-size:10.5px;font-weight:700;cursor:pointer;text-align:center;";
            btn.textContent=btnLabel;
            btn.onclick=function(e){
              if(e){try{e.preventDefault();e.stopImmediatePropagation();}catch(_){}}
              var lblEl=document.getElementById(lblId);
              if(lblEl)lblEl.textContent="Abriendo selector nativo...";
              postToEngine({action:"pickNativeAudio",slot:slot});
            };
            if(inp.parentNode)inp.parentNode.insertBefore(btn,inp);
          });
          mountMp3SeekControls();
        }catch(_){}
      }
      upgradeMp3InputsToNativeButtons();
      setTimeout(upgradeMp3InputsToNativeButtons,150);
      setTimeout(upgradeMp3InputsToNativeButtons,500);
      document.addEventListener("click",function(e){
        var t=e&&e.target;
        if(!t)return;
        if(t.id==="mp3Loader"||t.id==="mp3Loader2"){
          try{e.preventDefault();e.stopImmediatePropagation();}catch(_){}
          var slot=(t.id==="mp3Loader2")?2:1;
          var lblEl=document.getElementById(slot===2?"mp3Name2":"mp3Name");
          if(lblEl)lblEl.textContent="Abriendo selector nativo...";
          postToEngine({action:"pickNativeAudio",slot:slot});
        }
      },true);

      // Wrap C mutators in Stealth UI so every click/slider forwards live to Discord's audio engine
      if(typeof C==="object"&&C){
        var _sUpd=C.update;
        if(typeof _sUpd==="function"){
          C.update=function(){
            var r;try{r=_sUpd.apply(this,arguments);}catch(_){}
            scheduleParamSync();
            return r;
          };
        }
        var _sSave=C.saveParams;
        if(typeof _sSave==="function"){
          C.saveParams=function(){
            var r;try{r=_sSave.apply(this,arguments);}catch(_){}
            scheduleParamSync();
            return r;
          };
        }
        var _sSchedSave=C.scheduleSave;
        if(typeof _sSchedSave==="function"){
          C.scheduleSave=function(){
            var r;try{r=_sSchedSave.apply(this,arguments);}catch(_){}
            scheduleParamSync();
            return r;
          };
        }
        // Fallback chunked transfer ONLY for tiny legacy files (<12 MB); primary path uses native disk picker above!
        var _mp3AckResolvers={};
        window.__landerOnMp3ChunkAck=function(id){
          var fn=_mp3AckResolvers[String(id||"")];
          if(fn){delete _mp3AckResolvers[String(id||"")];fn();}
        };
        function streamMp3FileInChunks(file,slot){
          if(!file)return;
          var lblEl=document.getElementById(slot===2?"mp3Name2":"mp3Name");
          if(file.size>12*1024*1024){
            if(lblEl)lblEl.textContent="Usa el selector nativo para archivos >12 MB";
            postToEngine({action:"pickNativeAudio",slot:slot});
            return;
          }
          var txId="mp3_"+slot+"_"+Date.now()+"_"+Math.floor(Math.random()*10000);
          var chunkSize=256*1024;
          var total=Math.max(1,Math.ceil(file.size/chunkSize));
          var mime=file.type||"audio/mpeg";
          var fname=file.name||(slot===2?"audio2.mp3":"audio.mp3");
          postToEngine({action:"mp3Begin",slot:slot,id:txId,mime:mime,name:fname,total:total});
          var idx=0;
          function sendNext(){
            if(idx>=total){
              postToEngine({action:"mp3End",slot:slot,id:txId,mime:mime,name:fname});
              if(lblEl)lblEl.textContent=fname+" (Listo)";
              return;
            }
            var start=idx*chunkSize;
            var slice=file.slice(start,Math.min(file.size,start+chunkSize));
            var fr=new FileReader();
            fr.onload=function(){
              var res=String(fr.result||"");
              var ci=res.indexOf(",");
              var b64=ci>=0?res.slice(ci+1):res;
              var curIdx=idx;
              idx++;
              if(lblEl)lblEl.textContent="Cargando "+Math.round((idx/total)*100)+"% · "+fname;
              var ackKey=txId+"_"+curIdx;
              var done=false;
              var advance=function(){if(done)return;done=true;setTimeout(sendNext,8);};
              _mp3AckResolvers[ackKey]=advance;
              setTimeout(advance,650);
              postToEngine({action:"mp3Chunk",slot:slot,id:txId,ackKey:ackKey,idx:curIdx,total:total,b64:b64});
            };
            fr.onerror=function(){
              if(lblEl)lblEl.textContent="Error al leer audio";
            };
            fr.readAsDataURL(slice);
          }
          setTimeout(sendNext,15);
        }
        C.loadMp3=function(file){streamMp3FileInChunks(file,1);};
        C.loadMp32=function(file){streamMp3FileInChunks(file,2);};
        C.playMp3=function(){if(_mp3SeekState[1]){_mp3SeekState[1].playing=true;_mp3SeekState[1].lastWall=Date.now();}postToEngine({action:"playMp3",params:snapshotP()});return Promise.resolve();};
        C.stopMp3=function(){[1,2].forEach(function(s){if(_mp3SeekState[s]){_mp3SeekState[s].playing=false;_mp3SeekState[s].pos=0;_mp3SeekState[s].lockUntil=Date.now()+600;paintMp3SeekSlot(s);}});postToEngine({action:"stopMp3",params:snapshotP()});};
        C.playMp32=function(){if(_mp3SeekState[2]){_mp3SeekState[2].playing=true;_mp3SeekState[2].lastWall=Date.now();}postToEngine({action:"playMp32",params:snapshotP()});return Promise.resolve();};
        C.stopMp32=function(){if(_mp3SeekState[2]){_mp3SeekState[2].playing=false;_mp3SeekState[2].pos=0;_mp3SeekState[2].lockUntil=Date.now()+600;paintMp3SeekSlot(2);}postToEngine({action:"stopMp32",params:snapshotP()});};
        C.seekMp3=function(slot,seconds){commitMp3Seek(Number(slot)===2?2:1,Number(seconds)||0);return true;};
        C.startMicRecording=function(){C.isRecording=true;var b=document.getElementById('btnRecordMic');if(b){b.textContent='STOP REC';b.style.background='#da373c';b.style.color='#fff';}postToEngine({action:"startMicRecording",params:snapshotP()});};
        C.stopMicRecording=function(){C.isRecording=false;var b=document.getElementById('btnRecordMic');if(b){b.textContent='REC MIC';b.style.background='';b.style.color='';}postToEngine({action:"stopMicRecording",params:snapshotP()});};
        C.applyIOSFix=function(){postToEngine({action:"applyIOSFix",params:snapshotP()});};
        C.resetParams=function(){
          resetPToDefaults();
          refreshHookDOMFromP();
          if(typeof window.__yexSyncVstUIFromP==="function")window.__yexSyncVstUIFromP();if(typeof window.__landerRefreshPanUI==="function")window.__landerRefreshPanUI();
          postToEngine({action:"resetParams",params:snapshotP()});
        };
      }

      // v10.10 CLEAN CLOSE & INFINITE REOPEN IN STEALTH UI:
      // Closing or clicking "Apagar Hook" cleanly notifies Swift to hide StealthHookWebView
      // (NEVER sets __yex_killed or kills Discord's audio engine, so reopening always works 100%!).
      function bindStealthCloseControls(){
        try{
          var closeStealth=function(e){
            if(e){try{e.preventDefault();e.stopImmediatePropagation();}catch(_){}}
            try{localStorage.setItem("yex_min_col","0");}catch(_){}
            var pop=document.getElementById("ym-pop");
            if(pop)pop.classList.remove("on");
            postToEngine({action:"closeStealthUI"});
          };
          var killBtn=document.getElementById("ym-m-kill");
          if(killBtn&&!killBtn.__landerCloseWired){
            killBtn.__landerCloseWired=true;
            killBtn.textContent="Cerrar panel Hook";
            killBtn.onclick=closeStealth;
          }
          var origKill=document.getElementById("btnKillSwitch");
          if(origKill&&!origKill.__landerCloseWired){
            origKill.__landerCloseWired=true;
            origKill.onclick=closeStealth;
          }
          var acts=document.querySelector("#yex-root .ym-acts");
          if(acts&&!document.getElementById("ym-a-close")){
            var xb=document.createElement("button");
            xb.id="ym-a-close";
            xb.className="ym-ibtn";
            xb.title="Cerrar Hook";
            xb.innerHTML='<svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="6" y1="6" x2="18" y2="18"/><line x1="18" y1="6" x2="6" y2="18"/></svg>';
            xb.onclick=closeStealth;
            acts.appendChild(xb);
          }
          var pbtns=document.querySelector("#yex-root .ym-pbtns");
          if(pbtns&&!document.getElementById("ym-p-close")){
            var pxb=document.createElement("button");
            pxb.id="ym-p-close";
            pxb.className="ym-ibtn";
            pxb.title="Cerrar Hook";
            pxb.innerHTML='<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><line x1="6" y1="6" x2="18" y2="18"/><line x1="18" y1="6" x2="6" y2="18"/></svg>';
            pxb.onclick=closeStealth;
            pbtns.appendChild(pxb);
          }
        }catch(_){}
      }
      bindStealthCloseControls();
      setTimeout(bindStealthCloseControls,150);
      setTimeout(bindStealthCloseControls,500);

      // Also catch direct input/change/click events on #yex-root and all VST windows so nothing is ever missed
      document.addEventListener("input",function(e){if(e.target&&(e.target.id==="mp3Seek1"||e.target.id==="mp3Seek2"))return;if(e.target&&e.target.closest&&e.target.closest("#yex-root,#pv-wider,#quickhaas,#pnp,#polarity,#vst-wider,#vst-quickhaas,#vst-panipulator,#vst-polarity,#vst-spot-editor,#vst-panns,#vst-stereoenc,#vst-vumt,#vst-psypan,#vst-effector,#vst-precedence"))scheduleParamSync();},true);
      document.addEventListener("change",function(e){if(e.target&&(e.target.id==="mp3Seek1"||e.target.id==="mp3Seek2"))return;if(e.target&&e.target.closest&&e.target.closest("#yex-root,#pv-wider,#quickhaas,#pnp,#polarity,#vst-wider,#vst-quickhaas,#vst-panipulator,#vst-polarity,#vst-spot-editor,#vst-panns,#vst-stereoenc,#vst-vumt,#vst-psypan,#vst-effector,#vst-precedence"))scheduleParamSync();},true);

      // Receive live params from main Discord engine on startup
      window.__landerImportEngineParams=function(rawJson){
        try{
          var s=JSON.parse(rawJson);
          if(s&&typeof s==="object"&&typeof P==="object"&&P){
            Object.keys(s).forEach(function(k){if(k in P)P[k]=s[k];});
            try{localStorage.setItem("yex_params_v1",JSON.stringify(snapshotP()));}catch(_){}
            refreshHookDOMFromP();
            if(typeof window.__yexSyncVstUIFromP==="function")window.__yexSyncVstUIFromP();if(typeof window.__landerRefreshPanUI==="function")window.__landerRefreshPanUI();
          }
        }catch(_){}
      };

      // Receive live TX meter & Radar status from main Discord engine every 500ms
      window.__landerUpdateStealthMeter=function(rawJson){
        try{
          var snap=JSON.parse(rawJson);
          if(!snap)return;
          var db=Number(snap.txDb);
          var pk=Number(snap.txPeak);
          var meter=document.getElementById("micLevelMeter");
          if(meter){
            var shTag=snap.shakazReplaced>0?(" · SHAKAZ F32 ("+snap.shakazReplaced+")"):(snap.shakazActive?" · SHAKAZ F32":"");
            if(!isFinite(db)||db<=-59.5){
              meter.textContent="-inf dB"+shTag;
              meter.style.color="";
            }else{
              var sign=db>0?"+":"";
              meter.textContent="TX "+sign+db.toFixed(1)+" dB · PK "+Math.round(Math.min(2400,pk*100))+"%"+shTag;
              meter.style.color=db>0.2?"#4ade80":"";
            }
          }
          var pDb=document.getElementById("ym-pdb");
          if(pDb){
            pDb.textContent=(!isFinite(db)||db<=-59.5)?"-inf":((db>0?"+":"")+db.toFixed(1)+"dB");
          }
          var pDot=document.getElementById("ym-pdot");
          if(pDot){
            pDot.style.background=(db>0.2)?"#38bdf8":((db>-48)?"#23a55a":"#f0b232");
          }
          if(typeof C==="object"&&C){C.isRecording=Boolean(snap.isRecording);}
          var rBtn=document.getElementById("btnRecordMic");
          if(rBtn){
            if(snap.isRecording){
              var rs=Number(snap.recSec)||0;
              rBtn.textContent="STOP REC ("+Math.floor(rs/60)+":"+String(rs%60).padStart(2,"0")+")";
              rBtn.style.background="#da373c";rBtn.style.color="#fff";
            }else{
              rBtn.textContent="REC MIC";
              rBtn.style.background="";rBtn.style.color="";
            }
          }
          if(snap.recStatus&&snap.recStatus!==window.__landerLastRecStatus){
            window.__landerLastRecStatus=snap.recStatus;
            var mLbl=document.getElementById("mp3Name");
            if(mLbl&&snap.recStatus.indexOf("lista")>=0){mLbl.textContent=(snap.mp3FileName||"Grabación Mic")+" (Listo · PLAY)";}
          }
          if(typeof window.__landerRenderOpusTruth==="function"){
            window.__landerRenderOpusTruth(snap);
          }
          if(typeof window.__landerUpdateOver0Meter==="function"){
            window.__landerUpdateOver0Meter(snap);
          }
          if(typeof window.__landerTickVumtNeedles==="function"){
            window.__landerTickVumtNeedles(isFinite(db)?db:-60, isFinite(pk)?pk:0);
          }
          if(typeof window.__landerSyncMp3SeekUI==="function"){
            window.__landerSyncMp3SeekUI(snap);
          }
        }catch(_){}
      };

      // Continuously report visible Hook UI rects to Swift StealthContainerView for zero-lag pass-through hit-testing
      var _lastRectSig="";
      function reportStealthRects(){
        try{
          if(document.hidden||window.__landerStealthVisible===false||!window.webkit||!window.webkit.messageHandlers||!window.webkit.messageHandlers.stealthHookRects)return;
          var rects=[];
          var bodyKids=document.body?Array.from(document.body.children):[];
          for(var i=0;i<bodyKids.length;i++){
            var el=bodyKids[i];
            if(!el||el.tagName==="STYLE"||el.tagName==="SCRIPT")continue;
            var cs=window.getComputedStyle(el);
            if(!cs||cs.display==="none"||cs.visibility==="hidden"||parseFloat(cs.opacity||"1")<0.02)continue;
            var r=el.getBoundingClientRect();
            if(r&&r.width>6&&r.height>6){
              rects.push({x:Math.round(r.left),y:Math.round(r.top),w:Math.round(r.width),h:Math.round(r.height)});
            }
          }
          var sig=JSON.stringify(rects);
          if(sig!==_lastRectSig){
            _lastRectSig=sig;
            window.webkit.messageHandlers.stealthHookRects.postMessage(rects);
          }
        }catch(_){}
      }
      window.__landerReportStealthRects=reportStealthRects;
      var HOOK_SCALE_KEY="lander_hook_scale_v1";
      function readSavedHookScale(){
        try{
          var v=parseFloat(localStorage.getItem(HOOK_SCALE_KEY)||"1");
          if(isFinite(v)&&v>=0.5&&v<=1.15)return v;
        }catch(_){}
        return 1.0;
      }
      if(typeof window.__landerHookScale!=="number"||!isFinite(window.__landerHookScale)){
        window.__landerHookScale=readSavedHookScale();
      }
      function applyElementScaleAndClamp(el,isRoot){
        try{
          if(!el)return;
          var cs=window.getComputedStyle(el);
          if(!cs||cs.display==="none"||cs.visibility==="hidden")return;
          var vw=window.innerWidth||390,vh=window.innerHeight||844;
          var isLand=(vw>vh)||(vh<520);
          var padX=6;
          var minTop=isLand?6:Math.max(48,Math.min(76,Math.round(vh*0.08)));
          var padBot=isLand?6:10;
          var availW=Math.max(120,vw-padX*2);
          var availH=Math.max(120,vh-minTop-padBot);
          var userScale=Math.max(0.50,Math.min(1.10,Number(window.__landerHookScale)||1.0));
          var natW=el.offsetWidth||300,natH=el.offsetHeight||200;
          var effScale=userScale;
          if(isRoot&&el.classList&&el.classList.contains("ym-min")){
            effScale=userScale;
          }else{
            var fitScale=Math.min(1.0,availW/Math.max(1,natW),availH/Math.max(1,natH));
            effScale=Math.max(0.40,Math.min(1.10,Math.min(userScale,fitScale)));
          }
          el.style.transformOrigin="top left";
          el.style.transform=Math.abs(effScale-1)<0.004?"none":("scale("+effScale.toFixed(4)+")");
          el.dataset.landerScale=effScale.toFixed(4);
          var scaledW=natW*effScale,scaledH=natH*effScale;
          var curLeft=parseFloat(el.style.left);
          var curTop=parseFloat(el.style.top);
          if(!isFinite(curLeft)||!isFinite(curTop)){
            var rr=el.getBoundingClientRect();
            if(!isFinite(curLeft))curLeft=rr.left;
            if(!isFinite(curTop))curTop=rr.top;
          }
          var maxLeft=Math.max(padX,vw-scaledW-padX);
          var maxTop=Math.max(minTop,vh-scaledH-padBot);
          var nx=Math.max(padX,Math.min(maxLeft,isFinite(curLeft)?curLeft:padX+2));
          var ny=Math.max(minTop,Math.min(maxTop,isFinite(curTop)?curTop:minTop));
          el.style.left=Math.round(nx)+"px";
          el.style.top=Math.round(ny)+"px";
          el.style.right="auto";
          el.style.bottom="auto";
        }catch(_){}
      }
      window.__landerApplyElementScaleAndClamp=applyElementScaleAndClamp;
      function applyHookScaleAll(){
        try{
          var r=document.getElementById("yex-root");
          if(r)applyElementScaleAndClamp(r,true);
          var wins=document.querySelectorAll(".lvst.on");
          for(var i=0;i<wins.length;i++){
            applyElementScaleAndClamp(wins[i],false);
          }
        }catch(_){}
        reportStealthRects();
      }
      window.__landerApplyHookScaleAll=applyHookScaleAll;
      window.__landerSetHookScale=function(s){
        var v=Math.max(0.50,Math.min(1.10,Number(s)||1.0));
        window.__landerHookScale=v;
        try{localStorage.setItem(HOOK_SCALE_KEY,v.toFixed(2));}catch(_){}
        applyHookScaleAll();
        setTimeout(applyHookScaleAll,45);
      };
      function clampStealthHookIntoSafeArea(){
        applyHookScaleAll();
      }
      function bindRootScaleObserver(){
        try{
          var r=document.getElementById("yex-root");
          if(!r||r.__landerScaleObs)return;
          r.__landerScaleObs=true;
          var mo=new MutationObserver(function(){
            setTimeout(applyHookScaleAll,16);
          });
          mo.observe(r,{attributes:true,attributeFilter:["class"]});
        }catch(_){}
      }
      setTimeout(function(){bindRootScaleObserver();applyHookScaleAll();},50);
      setTimeout(reportStealthRects,90);
      setTimeout(function(){bindRootScaleObserver();applyHookScaleAll();bindStealthCloseControls();reportStealthRects();},350);
      setInterval(function(){if(!document.hidden&&window.__landerStealthVisible!==false)reportStealthRects();},4000);
      window.addEventListener("pointerup",function(){setTimeout(reportStealthRects,25);},{capture:true,passive:true});
      window.addEventListener("touchend",function(){setTimeout(reportStealthRects,25);},{capture:true,passive:true});
      window.addEventListener("click",function(){setTimeout(reportStealthRects,35);},{capture:true,passive:true});
      var onViewportOrient=function(){
        applyHookScaleAll();
        setTimeout(applyHookScaleAll,90);
        setTimeout(applyHookScaleAll,320);
      };
      window.addEventListener("resize",onViewportOrient,{passive:true});
      window.addEventListener("orientationchange",onViewportOrient,{passive:true});
    }else if(window.__landerHookEngineOnly){
      // Engine-only mode: zero Hook DOM/CSS in Discord WebView -> physically impossible to duplicate or leak in captures
      var purgeHookDom=function(){
        ['yex-root','yex-prio-btn','yex-deaf-btn','yex-debug-overlay','pv-wider','vst-wider','quickhaas','pnp','polarity','vst-spot-editor','vst-stereoenc','vst-vumt','vst-psypan','vst-effector','vst-precedence','vst-quickhaas','vst-panipulator','vst-polarity','fpx-bar','yex-float-css','lander-pan-vst-css'].forEach(function(id){
          var n=document.getElementById(id);
          if(n&&n.parentNode)n.parentNode.removeChild(n);
        });
      };
      purgeHookDom();
      setTimeout(purgeHookDom,400);
      setTimeout(purgeHookDom,1500);
    }else{
      if(window.__landerHookStreamHidden){applyStealthClass(true);}
      if(window.__landerHookUserVisible===false){applyUserVisClass(false);}
    }
    if(window.__landerVoiceX10Config&&window.__landerVoiceX10Config.enabled){
      setTimeout(function(){
        if(window.__landerHookBridge)window.__landerHookBridge.syncX10(window.__landerVoiceX10Config);
      },120);
    }

/*__LANDER_PAN_VST_UIS_V1026__*/
(function __landerInitPanVstRackV1026(){
  if(window.__landerHookEngineOnly || window.__landerPanVstInit) return;
  window.__landerPanVstInit = true;
  try{
    // Load authentic VST typography cleanly (non-blocking, crisp fallbacks offline)
    if(!document.getElementById('lander-vst-fonts') && document.head){
      var fl = document.createElement('link');
      fl.id = 'lander-vst-fonts';
      fl.rel = 'stylesheet';
      fl.href = 'https://fonts.googleapis.com/css2?family=Black+Ops+One&family=Caveat:wght@600&family=Kaushan+Script&family=Oswald:wght@500;600;700&family=Roboto+Slab:wght@700;900&display=swap';
      document.head.appendChild(fl);
    }

    var st = document.createElement('style');
    st.id = 'lander-pan-vst-css';
    st.textContent = [
      // Hide ALL old crude plugin boxes cleanly so only the 9 exact v10.26 studio VSTs appear
      '#fpx-bar,#pv-wider,#quickhaas,#pnp,#polarity{display:none!important;pointer-events:none!important;}',
      '.lp-hint{font-size:9px;color:rgba(255,255,255,0.48);text-align:center;padding:2px 6px 6px;letter-spacing:.2px;}',
      '.yx-chk-row.lp-pan-row{position:relative;cursor:pointer;display:flex;align-items:center;gap:6px;}',
      '.yx-chk-row.lp-pan-row label{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}',
      '.lp-open-btn{flex-shrink:0;padding:3px 7px;border-radius:5px;border:1px solid rgba(56,189,248,0.38);background:rgba(14,165,233,0.14);color:#7dd3fc;font-size:9px;font-weight:800;letter-spacing:.3px;cursor:pointer;touch-action:manipulation;line-height:1.2;}',
      '.lp-open-btn:active{background:rgba(56,189,248,0.34);color:#fff;}',
      // Floating Studio VST Window Shell
      '.lvst{position:fixed;display:none;z-index:99999999;user-select:none;-webkit-user-select:none;touch-action:none;box-sizing:border-box;}',
      '.lvst *{box-sizing:border-box;}',
      '.lvst.on{display:block;}',
      '.lvst-x{position:absolute;top:4px;right:4px;z-index:999!important;width:32px;height:32px;border-radius:6px;border:1px solid rgba(255,255,255,0.28);background:rgba(10,12,16,0.82);color:#f1f5f9;font-size:18px;font-weight:700;line-height:1;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;touch-action:manipulation;}',
      '.lvst-x:active{background:#dc2626;color:#fff;}',
      // Studio Spot Rack Launcher Bar (v10.32: opens REAL Studio VSTs, zero crude generic knobs)
      '#vst-spot-editor{top:52px;left:12px;width:356px;max-width:95vw;border-radius:10px;overflow:hidden;background:linear-gradient(180deg,rgba(22,26,35,0.97),rgba(13,16,23,0.97));border:1.5px solid rgba(56,189,248,0.32);box-shadow:0 16px 40px rgba(0,0,0,.85);color:#eef2ff;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text",sans-serif;}',
      '#vst-spot-editor .lvst-hdr{display:flex;align-items:center;justify-content:space-between;padding:6px 10px;background:linear-gradient(180deg,rgba(56,189,248,.14),rgba(255,255,255,.02));border-bottom:1px solid rgba(255,255,255,.1);cursor:move;}',
      '#vst-spot-editor .lvst-cls{background:rgba(255,255,255,.1);border:1px solid rgba(255,255,255,.22);color:#f1f5f9;width:30px;height:30px;border-radius:6px;font-size:17px;font-weight:700;cursor:pointer;touch-action:manipulation;display:flex;align-items:center;justify-content:center;padding:0;}',
      '#vst-spot-editor .se-body{padding:7px 9px 9px;max-height:56vh;overflow-y:auto;-webkit-overflow-scrolling:touch;touch-action:pan-y;}',
      '.sr-sub{font-size:9px;font-weight:700;text-transform:uppercase;letter-spacing:.55px;color:#94a3b8;margin:0 0 5px 1px;display:flex;align-items:center;justify-content:space-between;}',
      '.sr-chips{display:flex;flex-wrap:wrap;gap:5px;margin-bottom:6px;}',
      '.sr-chip{display:inline-flex;align-items:center;gap:5px;padding:4px 8px 4px 6px;border-radius:7px;border:1px solid rgba(255,255,255,0.14);background:rgba(255,255,255,0.05);color:#cbd5e1;font-size:10px;font-weight:700;cursor:pointer;touch-action:manipulation;}',
      '.sr-chip.active{border-color:rgba(52,211,153,0.58);background:rgba(16,185,129,0.16);color:#ecfdf5;}',
      '.sr-chip.open{border-color:rgba(56,189,248,0.85);background:rgba(14,165,233,0.24);color:#fff;box-shadow:0 0 10px rgba(56,189,248,0.25);}',
      '.sr-pwr{width:14px;height:14px;border-radius:50%;border:1.5px solid rgba(255,255,255,0.28);background:rgba(15,23,42,0.85);display:inline-flex;align-items:center;justify-content:center;cursor:pointer;padding:0;flex-shrink:0;}',
      '.sr-pwr.on{border-color:#34d399;background:#10b981;box-shadow:0 0 7px rgba(16,185,129,0.8);}',
      '.sr-more-btn{padding:2px 7px;border-radius:5px;border:1px solid rgba(255,255,255,0.15);background:rgba(255,255,255,0.06);color:#94a3b8;font-size:9px;font-weight:700;cursor:pointer;}',
      '.ed-acts{display:flex;gap:6px;margin-top:6px;}',
      '.ed-act{flex:1;padding:6px 8px;border-radius:7px;border:1px solid rgba(255,255,255,0.14);background:rgba(255,255,255,0.07);color:#f1f5f9;font-size:10px;font-weight:700;cursor:pointer;touch-action:manipulation;}',
      '.ed-act.pri{background:linear-gradient(180deg,#0ea5e9,#0284c7);border-color:#38bdf8;color:#fff;}',
      // 1. Polyverse WIDER 2.0 (#vst-wider) — explicit 860:390 geometry so iOS WebKit never measures 0px height
      '#vst-wider{top:74px;left:12px;width:540px;height:245px;aspect-ratio:860/390;border-radius:3px;overflow:hidden;background:#101520;box-shadow:0 24px 54px rgba(0,0,0,0.88),0 4px 12px rgba(0,0,0,0.68);}',
      // 2. Image-Line EFFECTOR (#vst-effector)
      '#vst-effector{top:58px;left:12px;width:460px;max-width:95vw;border-radius:3px;overflow:hidden;background:#353a3f;border:2px solid #1a1d20;box-shadow:0 22px 48px rgba(0,0,0,0.82),inset 0 1px 0 rgba(255,255,255,0.14);font-family:system-ui,-apple-system,sans-serif;}',
      '.ef-hdr{display:flex;align-items:center;justify-content:space-between;gap:6px;padding:6px 26px 6px 8px;background:linear-gradient(180deg,#646b72 0%,#575d64 58%,#4d535a 100%);border-bottom:2px solid #202327;box-shadow:inset 0 1px 0 rgba(255,255,255,0.18);cursor:move;}',
      '.ef-meter{display:flex;flex-direction:column;gap:3px;padding:4px 5px;border-radius:2px;flex:1;max-width:108px;background:#383d42;border:1px solid #262a2e;box-shadow:inset 0 1px 3px rgba(0,0,0,0.72);}',
      '.ef-mrow{display:grid;grid-template-columns:repeat(14,1fr);gap:2px;}',
      '.ef-led{display:block;height:4px;border-radius:0.5px;background:#50565d;}',
      '.ef-mid{display:grid;grid-template-columns:62px minmax(0,1fr) 62px;background:#363b40;}',
      '.ef-col{display:flex;flex-direction:column;align-items:center;justify-content:space-between;padding:8px 3px;}',
      '.ef-well{padding:7px;display:flex;align-items:stretch;gap:6px;background:#2a2e33;box-shadow:inset 0 2px 6px rgba(0,0,0,0.7);min-width:0;}',
      '.ef-pad{position:relative;flex:1;min-width:0;aspect-ratio:1/1;background:#262a2f;border:1px solid #4d545c;box-shadow:inset 0 0 12px rgba(0,0,0,0.55);cursor:crosshair;touch-action:none;overflow:hidden;display:grid;grid-template-columns:repeat(9,1fr);grid-template-rows:repeat(9,1fr);}',
      '.ef-cell{border-right:1px solid #3f454c;border-bottom:1px solid #3f454c;}',
      '.ef-cell:nth-child(9n){border-right:none;}',
      '.ef-cell:nth-child(n+73){border-bottom:none;}',
      '.ef-tcol{display:flex;flex-direction:column;justify-content:space-between;gap:2.5px;width:30px;flex-shrink:0;}',
      '.ef-tbtn{flex:1;border-radius:3px;font-family:"Oswald","Arial Narrow",sans-serif;font-size:9.5px;font-weight:700;cursor:pointer;padding:0;background:linear-gradient(180deg,#5d6876,#4e5966);color:#cfd6de;border:1px solid #2a2f35;}',
      '.ef-tbtn.on{background:linear-gradient(180deg,#ffbe16,#ffa200);color:#111;border-color:#ffd459;box-shadow:0 0 6px rgba(255,176,0,0.45);}',
      '.ef-grid{display:grid;grid-template-columns:repeat(6,1fr);gap:3px;padding:5px;background:#464c53;border-top:2px solid #1f2226;}',
      '.ef-mbtn{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:5px 2px;min-height:44px;border-radius:3px;cursor:pointer;background:linear-gradient(180deg,#34393f,#2a2e33);border:1px solid #1c1f23;color:#949da7;}',
      '.ef-mbtn.on{background:radial-gradient(ellipse at 50% 35%,#5af7ff 0%,#16d2ff 55%,#00a2f5 100%);border-color:#88f8ff;color:#0b151c;box-shadow:0 0 12px rgba(0,214,255,0.72),inset 0 1px 0 rgba(255,255,255,0.65);}',
      '.ef-mbtn span{margin-top:3px;font-family:"Oswald","Arial Narrow",sans-serif;font-size:9px;font-weight:600;letter-spacing:0.04em;line-height:1;}',
      // 3. Klanghelm VUMT deluxe (#vst-vumt)
      '#vst-vumt{top:52px;left:10px;width:520px;max-width:95vw;border-radius:4px;overflow:hidden;border:2px solid #222320;box-shadow:0 22px 48px rgba(0,0,0,0.82),inset 0 1px 0 rgba(255,255,255,0.35);font-family:system-ui,-apple-system,sans-serif;}',
      '#vst-vumt.creme{background:linear-gradient(180deg,#e7e1d2 0%,#d8d1be 50%,#cac2ad 100%);color:#1b1a17;}',
      '#vst-vumt.blue{background:linear-gradient(180deg,#4b5c6e 0%,#3d4d5e 52%,#2f3e4d 100%);color:#e6ebf0;}',
      '.vu-top{display:flex;align-items:center;justify-content:space-between;gap:6px;padding:5px 28px 5px 10px;cursor:move;}',
      '#vst-vumt.creme .vu-top{background:linear-gradient(180deg,#ede8da,#dad3bf);border-bottom:1px solid #9f9783;}',
      '#vst-vumt.blue .vu-top{background:linear-gradient(180deg,#546679,#3b4a5a);border-bottom:1px solid #1e2730;}',
      '.vu-pill{padding:2px 9px;border-radius:999px;font-size:9.5px;font-weight:700;cursor:pointer;}',
      '#vst-vumt.creme .vu-pill{background:linear-gradient(180deg,#beb59e,#a59b84);color:#1b1915;border:1.5px solid #857b66;}',
      '#vst-vumt.blue .vu-pill{background:linear-gradient(180deg,#3c4650,#262e36);color:#e6ebf0;border:1.5px solid #1a2026;}',
      '.vu-sub{display:flex;align-items:center;gap:10px;padding:4px 10px;font-size:8.5px;font-weight:700;overflow-x:auto;}',
      '#vst-vumt.creme .vu-sub{background:#e2dccb;border-bottom:1px solid #aba490;color:#25231e;}',
      '#vst-vumt.blue .vu-sub{background:#242d37;border-bottom:1px solid #161d24;color:#d5dde5;}',
      '.vu-meters{display:grid;grid-template-columns:1fr 1fr;gap:7px;padding:7px 9px 5px;}',
      '.vu-mframe{border-radius:3px;padding:5px;}',
      '#vst-vumt.creme .vu-mframe{background:linear-gradient(180deg,#8f9596,#b5bbbb 32%,#d4d8d6 75%,#e5e4dc);box-shadow:inset 0 2px 5px rgba(0,0,0,0.48),0 1px 0 rgba(255,255,255,0.65);}',
      '#vst-vumt.blue .vu-mframe{background:linear-gradient(180deg,#12161b,#232a32 45%,#37404a);box-shadow:inset 0 2px 6px rgba(0,0,0,0.85);}',
      '.vu-mface{position:relative;overflow:hidden;border-radius:2px;border:1px solid #353733;}',
      '#vst-vumt.creme .vu-mface{background:radial-gradient(ellipse at 50% 78%,#f1efe4 0%,#dfdecb 65%,#c5c5b4 100%);}',
      '#vst-vumt.blue .vu-mface{background:radial-gradient(ellipse at 50% 78%,#e8ead2 0%,#d1d6b8 65%,#aeb596 100%);}',
      '.vu-hood{pointer-events:none;position:absolute;inset:0;z-index:2;background:linear-gradient(180deg,rgba(0,0,0,0.42) 0%,rgba(0,0,0,0.16) 16%,transparent 34%,transparent 82%,rgba(0,0,0,0.16) 100%),linear-gradient(90deg,rgba(0,0,0,0.22) 0%,transparent 10%,transparent 90%,rgba(0,0,0,0.22) 100%);}',
      '.vu-dig{position:absolute;bottom:4px;z-index:3;padding:1px 6px;border-radius:2px;font-size:11px;font-weight:700;font-variant-numeric:tabular-nums;background:rgba(136,138,128,0.38);box-shadow:inset 0 1px 2px rgba(0,0,0,0.22);color:#1f1f1d;}',
      '.vu-mid{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-around;gap:6px;padding:6px 8px;}',
      '.vu-kbtn{border-radius:2px;font-size:9px;font-weight:700;cursor:pointer;line-height:1.05;}',
      '#vst-vumt.creme .vu-kbtn{background:linear-gradient(180deg,#c1b9a3,#a59c87);color:#23211c;border:1.5px solid #756e5c;box-shadow:inset 0 1px 0 rgba(255,255,255,0.28),0 1px 2px rgba(0,0,0,0.38);}',
      '#vst-vumt.blue .vu-kbtn{background:linear-gradient(180deg,#3c4753,#273039);color:#d2dae2;border:1.5px solid #181e24;box-shadow:inset 0 1px 0 rgba(255,255,255,0.12),0 1px 2px rgba(0,0,0,0.45);}',
      '#vst-vumt .vu-kbtn.on{background:radial-gradient(ellipse at 50% 45%,#fffef2 0%,#efe6c2 62%,#d4c694 100%)!important;color:#1b1915!important;border-color:#8a7f5b!important;box-shadow:0 0 10px rgba(255,244,196,0.92),inset 0 1px 0 rgba(255,255,255,0.95)!important;}',
      '.vu-deck{display:grid;grid-template-columns:repeat(3,1fr);gap:2px;margin:0 6px 6px;border-radius:3px;overflow:hidden;background:#171918;border:1.5px solid #1e211f;}',
      '.vu-mod{padding:6px 5px;display:flex;flex-direction:column;justify-content:space-between;background-color:#2e322f;background-image:radial-gradient(rgba(255,255,255,0.06) 1px,transparent 0),radial-gradient(rgba(0,0,0,0.28) 1px,transparent 0);background-size:4px 4px,5px 5px;color:#e2e4df;}',
      '#vst-vumt.blue .vu-mod{background-color:#131619;}',
      '.vu-foot{padding:3px;text-align:center;font-family:"Caveat",cursive;font-size:18px;font-weight:600;line-height:1.1;}',
      '#vst-vumt.creme .vu-foot{background:#cfc5ae;border-top:1px solid #968d78;color:#1d1c19;}',
      '#vst-vumt.blue .vu-foot{background:#394959;border-top:1px solid #202b36;color:#f1f3f5;}',
      // 4. Boz Digital Labs PANIPULATOR 3 (#vst-panipulator)
      '#vst-panipulator{top:72px;left:12px;width:510px;max-width:95vw;border-radius:2px;overflow:hidden;border:1px solid #0e100c;box-shadow:0 22px 48px rgba(0,0,0,0.82);font-family:system-ui,-apple-system,sans-serif;}',
      '.pn-bar{display:flex;align-items:center;justify-content:space-between;gap:4px;padding:3px 26px 3px 6px;background:linear-gradient(180deg,#272520,#151512);border-bottom:1px solid #0b0c0a;color:#e5e2d5;cursor:move;font-size:10px;}',
      '.pn-ico{width:16px;height:15px;display:inline-flex;align-items:center;justify-content:center;border:1px solid #726e5e;background:#1a1a16;color:#e6dfc3;font-size:8px;}',
      '.pn-body{position:relative;padding:9px 10px 8px;background:radial-gradient(ellipse at 50% 28%,#47543b 0%,#37442d 55%,#273120 100%);box-shadow:inset 0 2px 10px rgba(0,0,0,0.48);}',
      '.pn-grid{position:relative;z-index:2;display:grid;grid-template-columns:1fr auto 1fr;align-items:start;gap:8px;}',
      '.pn-btn{width:42px;height:41px;padding:4px;border:none;border-radius:1.5px;cursor:pointer;position:relative;box-shadow:0 7px 10px -2px rgba(0,0,0,0.72),0 2px 4px rgba(0,0,0,0.65),inset 0 1px 0 rgba(255,255,255,0.26);}',
      '.pn-btn.lg{width:82px;height:80px;padding:6px;}',
      '.pn-btn.c-green{background:linear-gradient(180deg,#a49f83,#747059 48%,#373528);}',
      '.pn-btn.c-blue,.pn-btn.c-red,.pn-btn.c-teal,.pn-btn.c-purple,.pn-btn.c-yellow{background:linear-gradient(180deg,#4e524c,#222421 48%,#090a09);}',
      '.pn-cap{width:100%;height:100%;display:flex;align-items:center;justify-content:center;border:1px solid rgba(0,0,0,0.78);font-weight:700;position:relative;overflow:hidden;border-radius:1px;}',
      '.pn-btn.c-green .pn-cap{background:linear-gradient(180deg,#2d4428,#22341e);color:#859680;}',
      '.pn-btn.c-green.on .pn-cap{background:radial-gradient(circle at 50% 48%,#98f85c 0%,#5fd431 54%,#2d8714 100%);color:#11220c;box-shadow:0 0 14px rgba(102,232,62,0.72),inset 0 0 6px rgba(255,255,255,0.42);}',
      '.pn-btn.c-blue .pn-cap{background:linear-gradient(180deg,#1e2842,#141c2f);color:#6f81a8;}',
      '.pn-btn.c-blue.on .pn-cap{background:radial-gradient(circle at 50% 48%,#90b8ff 0%,#5586ff 55%,#234ec9 100%);color:#0b1429;box-shadow:0 0 14px rgba(84,138,255,0.78),inset 0 0 6px rgba(255,255,255,0.45);}',
      '.pn-btn.c-red .pn-cap{background:linear-gradient(180deg,#59251b,#3a1610);color:#a86b5e;}',
      '.pn-btn.c-red.on .pn-cap{background:radial-gradient(circle at 50% 46%,#ff633d 0%,#e4391d 58%,#ad200d 100%);color:#260b07;box-shadow:0 0 20px rgba(255,76,38,0.78),inset 0 0 9px rgba(255,210,160,0.32);}',
      '.pn-btn.c-teal .pn-cap{background:linear-gradient(180deg,#193732,#102521);color:#6d938d;}',
      '.pn-btn.c-teal.on .pn-cap{background:radial-gradient(circle at 50% 48%,#54f7de 0%,#17cfb4 58%,#0a8271 100%);color:#072722;box-shadow:0 0 14px rgba(30,224,198,0.75),inset 0 0 6px rgba(255,255,255,0.44);}',
      '.pn-btn.c-purple .pn-cap{background:linear-gradient(180deg,#3c223f,#271529);color:#947297;}',
      '.pn-btn.c-purple.on .pn-cap{background:radial-gradient(circle at 50% 48%,#e484e8 0%,#bc52c2 58%,#7d2684 100%);color:#210a24;box-shadow:0 0 14px rgba(206,92,214,0.7),inset 0 0 6px rgba(255,255,255,0.38);}',
      '.pn-btn.c-yellow .pn-cap{background:linear-gradient(180deg,#3a3d29,#27291b);color:#7c7f6c;}',
      '.pn-btn.c-yellow.on .pn-cap{background:radial-gradient(circle at 50% 48%,#f6eb58 0%,#d4c422 58%,#8f800d 100%);color:#211e06;box-shadow:0 0 14px rgba(235,220,52,0.74),inset 0 0 6px rgba(255,255,255,0.4);}',
      '.pn-dymo{display:inline-flex;align-items:center;justify-content:center;padding:2px 6px;font-family:monospace;font-size:7px;font-weight:600;letter-spacing:0.18em;text-transform:uppercase;background:linear-gradient(180deg,#1b1d19,#121411);color:#9b9e90;box-shadow:0 2px 4px rgba(0,0,0,0.72);border-radius:1px;}',
      // 5. IEM StereoEncoder (#vst-stereoenc)
      '#vst-stereoenc{top:64px;left:12px;width:500px;max-width:95vw;border-radius:3px;overflow:hidden;background:#2d2d2d;border:1px solid #1b1b1b;box-shadow:0 22px 48px rgba(0,0,0,0.78);color:#fff;font-family:system-ui,-apple-system,sans-serif;}',
      '.ie-hdr{display:flex;align-items:center;justify-content:space-between;padding:8px 28px 7px 12px;cursor:move;}',
      '.ie-body{display:grid;grid-template-columns:1fr 1fr;gap:10px;padding:9px 12px 6px;align-items:center;}',
      '@media(max-width:440px){.ie-body{grid-template-columns:1fr;}.pn-grid{gap:4px;}.pn-btn{width:34px;height:33px;}.pn-btn.lg{width:66px;height:64px;}}',
      // 6. Venn Audio Quick Haas (#vst-quickhaas)
      '#vst-quickhaas{top:88px;left:20px;width:264px;height:264px;border-radius:2px;overflow:hidden;background:#cccccc;border:1px solid #3c3c3c;box-shadow:0 18px 36px rgba(0,0,0,0.68);font-family:system-ui,-apple-system,sans-serif;}',
      '.qh-hdr{display:flex;align-items:center;justify-content:center;gap:9px;height:44px;padding:0 40px 0 10px;background:#333333;color:#fff;cursor:move;position:relative;z-index:1;}',
      '.qh-rb{width:26px;height:26px;border-radius:6px;background:#b6b8d2;display:flex;align-items:center;justify-content:center;border:none;cursor:pointer;padding:0;}',
      '.qh-rb.on::after{content:"";width:13.5px;height:13.5px;border-radius:50%;background:#111;display:block;}',
      // 7. Sleepy-Time Records PØLARITY (#vst-polarity)
      '#vst-polarity{top:96px;left:24px;width:268px;height:230px;border-radius:5px;overflow:hidden;background:linear-gradient(180deg,#0969c6 0%,#05519e 52%,#023770 100%);border:1.5px solid #040d18;box-shadow:0 18px 36px rgba(0,0,0,0.72),inset 0 1px 0 rgba(92,178,255,0.75),inset 0 -1.5px 3px rgba(0,0,0,0.55);font-family:system-ui,-apple-system,sans-serif;padding:12px 14px 14px;}',
      '.pl-led{width:12px;height:12px;border-radius:50%;border:1.5px solid #050a05;background:radial-gradient(circle at 38% 32%,#1d8a1d 0%,#095b09 62%,#032d03 100%);box-shadow:inset 0 1px 2px rgba(0,0,0,0.75);}',
      '.pl-led.on{background:radial-gradient(circle at 40% 35%,#b8ff94 0%,#20ff00 55%,#00a800 100%);box-shadow:0 0 12px #20ff00,0 0 5px #66ff44;}',
      '.pl-key{width:42px;height:39px;border-radius:4.5px;border:1.5px solid #090c10;background:linear-gradient(180deg,#b5b5b5 0%,#8d8d8d 60%,#747474 100%);box-shadow:0 2px 4px rgba(0,0,0,0.52),inset 0 1.5px 0 rgba(255,255,255,0.75);}',
      '.pl-key.on{background:linear-gradient(180deg,#4b4b4b 0%,#393939 100%);box-shadow:inset 0 2px 5px rgba(0,0,0,0.68);}',
      // 8. GFM Psypan (#vst-psypan)
      '#vst-psypan{top:92px;left:18px;width:332px;height:220px;max-width:94vw;border-radius:3px;overflow:hidden;background:#363636;border:1.5px solid #1b1b1b;box-shadow:0 20px 40px rgba(0,0,0,0.74);font-family:system-ui,-apple-system,sans-serif;}',
      // 9. BlueLab BL-Precedence (#vst-precedence)
      '#vst-precedence{top:96px;left:18px;width:430px;max-width:94vw;aspect-ratio:2/1;min-height:210px;border-radius:2px;overflow:hidden;background:#000;border:1px solid #18181f;box-shadow:0 22px 44px rgba(0,0,0,0.85);font-family:system-ui,-apple-system,sans-serif;}',
      // Landscape (Horizontal iPhone) compact studio layout — guarantees 100% visibility of Effector, VUMT, Wider, Panipulator, StereoEncoder & Hook without clipping
      '@media(max-height:520px),(orientation:landscape){' +
        '#yex-root{max-height:calc(100vh - 14px)!important;}' +
        '#vst-spot-editor{max-height:calc(100vh - 14px);}' +
        '#vst-spot-editor .se-body{max-height:calc(100vh - 54px);}' +
        '#vst-wider{width:460px;height:209px;}' +
        '#vst-effector{width:440px;max-width:calc(100vw - 16px);}' +
        '.ef-hdr{padding:3px 26px 3px 7px;}' +
        '.ef-mid{grid-template-columns:54px minmax(0,1fr) 54px;}' +
        '.ef-col{padding:4px 2px;}' +
        '.ef-well{padding:4px;gap:5px;justify-content:center;align-items:center;}' +
        '.ef-pad{flex:0 0 156px;width:156px;height:156px;aspect-ratio:1/1;}' +
        '.ef-tcol{width:28px;height:156px;gap:2px;}' +
        '.ef-tbtn{font-size:8.5px;}' +
        '.ef-grid{padding:4px;gap:2.5px;}' +
        '.ef-mbtn{min-height:30px;padding:3px 2px;}' +
        '.ef-mbtn span{margin-top:2px;font-size:8px;}' +
        '.vu-top{padding:3px 26px 3px 8px;}' +
        '.vu-sub{padding:2px 8px;}' +
        '.vu-meters{gap:5px;padding:4px 7px 3px;}' +
        '.vu-mframe{padding:3px;}' +
        '.vu-mid{padding:3px 6px;gap:4px;}' +
        '.vu-deck{margin:0 5px 4px;}' +
        '.vu-mod{padding:4px 4px;}' +
        '.vu-foot{padding:2px;font-size:13px;}' +
        '.pn-body{padding:6px 8px 6px;}' +
        '.pn-btn{width:36px;height:35px;}' +
        '.pn-btn.lg{width:68px;height:66px;}' +
        '.ie-hdr{padding:5px 26px 4px 10px;}' +
        '.ie-body{padding:5px 10px 4px;gap:8px;}' +
      '}'
    ].join('\n');
    document.head.appendChild(st);

    // --- State & Storage ---
    var CUSTOM_KEY = 'lander_pan_custom_spots_v1';
    var loadCustomMap = function(){ try{ var r = localStorage.getItem(CUSTOM_KEY); return r ? JSON.parse(r) : {}; }catch(_){ return {}; } };
    var saveCustomSpot = function(id, cfg){ try{ var m = loadCustomMap(); m[id] = JSON.parse(JSON.stringify(cfg)); localStorage.setItem(CUSTOM_KEY, JSON.stringify(m)); }catch(_){} };
    var resetCustomSpot = function(id){ try{ var m = loadCustomMap(); delete m[id]; localStorage.setItem(CUSTOM_KEY, JSON.stringify(m)); }catch(_){} };

    var liveCfg = window.__landerParsePanCfg();
    var currentSpotId = (typeof P === 'object' && P && P._panPresetId) ? P._panPresetId : 'off';

    function commitLive(skipEditorRebuild, immediateFlush){
      if(typeof P === 'object' && P){
        P._panPresetId = currentSpotId;
        P._panRackJson = JSON.stringify(liveCfg);
        if(typeof saveP === 'function') saveP();
        if(typeof C === 'object' && C){
          if(!C._dspEngaged && typeof C.update === 'function'){
            try{ C.update(); }catch(_){}
          } else if(C._panRack && C.engineCtx){
            try{ window.__landerApplyPanRack(C._panRack, C.engineCtx); }catch(_){}
          }
          if(typeof C.ensureFullDSP === 'function' && C.needsFullDSP && C.needsFullDSP()){
            try{ C.ensureFullDSP(); }catch(_){}
          }
        }
        if(window.__landerHookUIMode !== 'stealth-ui' && typeof window.__yexReapply === 'function'){ try{ window.__yexReapply(); }catch(_){} }
        if(immediateFlush && window.__landerFlushStealthSync) window.__landerFlushStealthSync();
        else if(window.__landerScheduleStealthSync) window.__landerScheduleStealthSync();
      }
      syncAllPluginUIs();
      if(typeof syncPluginTabSwitches === 'function') syncPluginTabSwitches();
      if(typeof syncSpotBarUI === 'function') syncSpotBarUI();
    }

    var topZ = 10000010;
    function bringFront(el){ if(el){ topZ++; el.style.zIndex = String(topZ); } }
    function bindCloseBtn(win, onClose){
      if(!win) return;
      var btn = win.querySelector('.lvst-x, .lvst-cls');
      if(!btn) return;
      btn.setAttribute('data-nodrag', '1');
      var lastFire = 0;
      var fire = function(e){
        if(e){ try{ e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }catch(_){} }
        var now = Date.now();
        if(now - lastFire < 220) return;
        lastFire = now;
        try{ onClose(); }catch(_){}
      };
      btn.addEventListener('pointerdown', function(e){
        try{ e.preventDefault(); e.stopPropagation(); e.stopImmediatePropagation(); }catch(_){}
      }, true);
      btn.addEventListener('pointerup', fire, true);
      btn.addEventListener('click', fire, true);
    }
    function makeDraggable(win, handle){
      if(!win || !handle) return;
      var dragging = false, sx = 0, sy = 0, ox = 0, oy = 0;
      handle.addEventListener('pointerdown', function(e){
        if(e.target && e.target.closest && e.target.closest('button,.lvst-x,.lvst-cls,input,select,[data-nodrag]')) return;
        var r = win.getBoundingClientRect();
        if(e.clientX >= r.right - 38 && e.clientY <= r.top + 38) return;
        bringFront(win);
        dragging = true; sx = e.clientX; sy = e.clientY;
        ox = r.left; oy = r.top;
        try{ handle.setPointerCapture(e.pointerId); }catch(_){}
      });
      handle.addEventListener('pointermove', function(e){
        if(!dragging) return;
        var vw = window.innerWidth || 400, vh = window.innerHeight || 700;
        var isLand = (vw > vh) || (vh < 520);
        var sc = parseFloat(win.dataset.landerScale) || 1;
        var sw = (win.offsetWidth || 300) * sc;
        var minTop = isLand ? 4 : 24;
        var nx = Math.max(4, Math.min(Math.max(4, vw - Math.min(sw, 90)), ox + (e.clientX - sx)));
        var ny = Math.max(minTop, Math.min(Math.max(minTop, vh - 44), oy + (e.clientY - sy)));
        win.style.left = Math.round(nx) + 'px'; win.style.top = Math.round(ny) + 'px'; win.style.right = 'auto'; win.style.bottom = 'auto';
      });
      var stop = function(){ if(!dragging) return; dragging = false; if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25); };
      handle.addEventListener('pointerup', stop);
      handle.addEventListener('pointercancel', stop);
    }
    function clampWinIntoView(win){
      if(!win) return;
      if(typeof window.__landerApplyElementScaleAndClamp === 'function'){
        window.__landerApplyElementScaleAndClamp(win, false);
        return;
      }
      var vw = window.innerWidth || 400, vh = window.innerHeight || 700;
      var isLand = (vw > vh) || (vh < 520);
      var r = win.getBoundingClientRect();
      var w = r.width || 300, h = r.height || 240;
      var minTop = isLand ? 6 : 36;
      var nx = Math.max(6, Math.min(Math.max(6, vw - Math.min(w, vw - 12) - 6), r.left || 12));
      var ny = Math.max(minTop, Math.min(Math.max(minTop, vh - Math.min(h, vh - minTop - 8) - 8), r.top || minTop));
      win.style.left = Math.round(nx) + 'px'; win.style.top = Math.round(ny) + 'px';
    }

    // Touch-friendly vertical knob drag binder with double-tap reset
    function bindKnobDrag(el, opts){
      var dragging = false, sy = 0, sv = 0, lastTap = 0;
      el.addEventListener('pointerdown', function(e){
        e.preventDefault(); e.stopPropagation();
        var now = Date.now();
        if(now - lastTap < 310){
          lastTap = 0;
          opts.set(opts.def);
          commitLive();
          return;
        }
        lastTap = now;
        dragging = true; sy = e.clientY; sv = opts.get();
        try{ el.setPointerCapture(e.pointerId); }catch(_){}
      });
      el.addEventListener('pointermove', function(e){
        if(!dragging) return;
        e.preventDefault();
        var span = opts.max - opts.min;
        var sens = opts.sens || 150;
        var nv = sv + ((sy - e.clientY) / sens) * span;
        nv = Math.max(opts.min, Math.min(opts.max, nv));
        if(opts.step) nv = Math.round(nv / opts.step) * opts.step;
        opts.set(nv);
        commitLive();
      });
      var up = function(){ dragging = false; };
      el.addEventListener('pointerup', up);
      el.addEventListener('pointercancel', up);
    }

    // (v10.32: Removed legacy crude generic knob cards — Paneos now launch the exact real Studio VST windows)

    // =========================================================================
    // 1. POLYVERSE x INFECTED MUSHROOM WIDER 2.0 (#vst-wider) — 100.0% EXACT
    // =========================================================================
    var eWD = document.createElement('div'); eWD.id = 'vst-wider'; eWD.className = 'lvst';
    var WD_SLATS = 38, WD_EXTRA = 16, WD_LOG_MIN = Math.log(20), WD_LOG_MAX = Math.log(20000);
    function wdHzToNorm(hz){ return (Math.log(Math.max(20, Math.min(20000, hz))) - WD_LOG_MIN) / (WD_LOG_MAX - WD_LOG_MIN); }
    function wdNormToHz(n){ return Math.round(Math.exp(WD_LOG_MIN + Math.max(0, Math.min(1, n)) * (WD_LOG_MAX - WD_LOG_MIN))); }
    function wdFmtHz(hz){ if(hz >= 10000) return (hz/1000).toFixed(1)+' kHz'; if(hz >= 1000) return (hz/1000).toFixed(2)+' kHz'; return Math.round(hz)+' Hz'; }
    function wdPolar(deg, r){ var rad = deg * Math.PI / 180; return { x: 430 + Math.cos(rad)*r, y: 274 + Math.sin(rad)*r }; }
    function wdArc(a0, a1, r){ var p0 = wdPolar(a0, r), p1 = wdPolar(a1, r), lg = (a1 - a0) > 180 ? 1 : 0; return 'M '+p0.x.toFixed(2)+' '+p0.y.toFixed(2)+' A '+r+' '+r+' 0 '+lg+' 1 '+p1.x.toFixed(2)+' '+p1.y.toFixed(2); }
    var wdLinesL = '', wdLinesR = '';
    for(var wi = 0; wi < WD_SLATS + WD_EXTRA; wi++){
      var xl = 372 - wi * 9.45, xr = 488 + wi * 9.45;
      wdLinesL += '<line id="wd-sl-L-'+wi+'" x1="'+xl.toFixed(2)+'" y1="262" x2="'+(xl+108).toFixed(2)+'" y2="68" stroke="url(#wd-slat-off)" stroke-width="2.65" stroke-linecap="round"/>';
      wdLinesR += '<line id="wd-sl-R-'+wi+'" x1="'+xr.toFixed(2)+'" y1="262" x2="'+(xr-108).toFixed(2)+'" y2="68" stroke="url(#wd-slat-off)" stroke-width="2.65" stroke-linecap="round"/>';
    }
    eWD.innerHTML =
      '<button type="button" class="lvst-x" id="wd-cls" title="Cerrar">×</button>' +
      '<svg id="wd-svg" viewBox="0 0 860 390" width="540" height="245" preserveAspectRatio="xMidYMid meet" style="width:100%;height:100%;display:block;font-family:system-ui,-apple-system,sans-serif;">' +
        '<defs>' +
          '<linearGradient id="wd-top-steel" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#1b2230"/><stop offset="8%" stop-color="#2c3748"/><stop offset="48%" stop-color="#263143"/><stop offset="100%" stop-color="#1d2738"/></linearGradient>' +
          '<linearGradient id="wd-mid-steel" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#283447"/><stop offset="48%" stop-color="#212c3d"/><stop offset="100%" stop-color="#182130"/></linearGradient>' +
          '<linearGradient id="wd-bottom-chin" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#121824"/><stop offset="55%" stop-color="#171f2e"/><stop offset="100%" stop-color="#101520"/></linearGradient>' +
          '<linearGradient id="wd-side-rail-l" x1="0" y1="0" x2="1" y2="0"><stop offset="0%" stop-color="#0f141e"/><stop offset="35%" stop-color="#273142"/><stop offset="75%" stop-color="#1c2534"/><stop offset="100%" stop-color="#0c111a"/></linearGradient>' +
          '<linearGradient id="wd-side-rail-r" x1="0" y1="0" x2="1" y2="0"><stop offset="0%" stop-color="#0c111a"/><stop offset="25%" stop-color="#1c2534"/><stop offset="65%" stop-color="#273142"/><stop offset="100%" stop-color="#0f141e"/></linearGradient>' +
          '<linearGradient id="wd-cavity-bg" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#080f19"/><stop offset="55%" stop-color="#0d1726"/><stop offset="100%" stop-color="#09111d"/></linearGradient>' +
          '<linearGradient id="wd-overhang-shadow" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="rgba(4,8,14,0.88)"/><stop offset="26%" stop-color="rgba(4,8,14,0.34)"/><stop offset="76%" stop-color="rgba(4,8,14,0)"/><stop offset="100%" stop-color="rgba(4,8,14,0.48)"/></linearGradient>' +
          '<linearGradient id="wd-slat-cyan" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#0b86de"/><stop offset="45%" stop-color="#1ebaff"/><stop offset="100%" stop-color="#35d2ff"/></linearGradient>' +
          '<linearGradient id="wd-slat-off" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#172333"/><stop offset="55%" stop-color="#26364b"/><stop offset="100%" stop-color="#1f2d40"/></linearGradient>' +
          '<pattern id="wd-brush-pat" width="12" height="12" patternUnits="userSpaceOnUse" patternTransform="rotate(-34)"><line x1="0" y1="0" x2="0" y2="12" stroke="rgba(255,255,255,0.032)" stroke-width="1"/><line x1="5" y1="0" x2="5" y2="12" stroke="rgba(0,0,0,0.055)" stroke-width="1"/></pattern>' +
          '<linearGradient id="wd-knob-bezel" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stop-color="#4f5d70"/><stop offset="38%" stop-color="#333e4f"/><stop offset="100%" stop-color="#141b26"/></linearGradient>' +
          '<radialGradient id="wd-knob-screen" cx="50%" cy="76%" r="68%"><stop offset="0%" stop-color="#21344d"/><stop offset="58%" stop-color="#121c2a"/><stop offset="100%" stop-color="#0a1019"/></radialGradient>' +
          '<radialGradient id="wd-power-halo" cx="50%" cy="50%" r="55%"><stop offset="0%" stop-color="rgba(34,196,255,0.28)"/><stop offset="60%" stop-color="rgba(22,130,210,0.08)"/><stop offset="100%" stop-color="rgba(0,0,0,0)"/></radialGradient>' +
          '<filter id="wd-plate-shadow" x="-6%" y="-10%" width="112%" height="145%"><feDropShadow dx="0" dy="8" stdDeviation="7" flood-color="#04070d" flood-opacity="0.82"/></filter>' +
          '<filter id="wd-knob-shadow" x="-25%" y="-25%" width="150%" height="160%"><feDropShadow dx="0" dy="6" stdDeviation="6" flood-color="#02050a" flood-opacity="0.85"/></filter>' +
          '<filter id="wd-cyan-glow" x="-15%" y="-15%" width="130%" height="130%"><feGaussianBlur stdDeviation="2.0" result="blur"/><feMerge><feMergeNode in="blur"/><feMergeNode in="SourceGraphic"/></feMerge></filter>' +
          '<filter id="wd-brush-logo" x="-8%" y="-12%" width="116%" height="132%"><feDropShadow dx="1.5" dy="3.5" stdDeviation="2.2" flood-color="#03070e" flood-opacity="0.85"/></filter>' +
          '<clipPath id="wd-clip-left"><path d="M 12,86 C 85,126 155,156 238,172 C 296,182 346,186 382,188 L 382,199 C 325,214 252,238 170,248 C 118,252 64,242 12,230 Z"/></clipPath>' +
          '<clipPath id="wd-clip-right"><path d="M 848,86 C 775,126 705,156 622,172 C 564,182 514,186 478,188 L 478,199 C 535,214 608,238 690,248 C 742,252 796,242 848,230 Z"/></clipPath>' +
        '</defs>' +
        '<rect x="0" y="0" width="860" height="390" fill="url(#wd-bottom-chin)"/>' +
        '<rect x="10" y="76" width="840" height="190" fill="url(#wd-cavity-bg)"/>' +
        '<g id="wd-wing" data-nodrag="1" style="cursor:ew-resize;touch-action:none;">' +
          '<rect x="12" y="82" width="836" height="175" fill="transparent"/>' +
          '<g clip-path="url(#wd-clip-left)">' + wdLinesL + '<line id="wd-glow-L" x1="0" y1="262" x2="108" y2="68" stroke="#d6f5ff" stroke-width="3.8" opacity="0" filter="url(#wd-cyan-glow)"/><rect x="12" y="84" width="372" height="170" fill="url(#wd-overhang-shadow)" pointer-events="none"/></g>' +
          '<g clip-path="url(#wd-clip-right)">' + wdLinesR + '<line id="wd-glow-R" x1="0" y1="262" x2="-108" y2="68" stroke="#d6f5ff" stroke-width="3.8" opacity="0" filter="url(#wd-cyan-glow)"/><rect x="476" y="84" width="372" height="170" fill="url(#wd-overhang-shadow)" pointer-events="none"/></g>' +
        '</g>' +
        '<g id="wd-drag" filter="url(#wd-plate-shadow)" style="cursor:move;">' +
          '<path d="M 10,0 L 850,0 L 850,86 C 776,126 706,156 622,172 C 566,182 514,186 480,188 L 484,154 C 484.5,149 480,147.5 474,148.5 C 446,153.5 414,153.5 386,148.5 C 380,147.5 375.5,149 376,154 L 380,188 C 346,186 294,182 238,172 C 154,156 84,126 10,86 Z" fill="url(#wd-top-steel)"/>' +
          '<path d="M 10,0 L 850,0 L 850,86 C 776,126 706,156 622,172 C 566,182 514,186 480,188 L 484,154 C 484.5,149 480,147.5 474,148.5 C 446,153.5 414,153.5 386,148.5 C 380,147.5 375.5,149 376,154 L 380,188 C 346,186 294,182 238,172 C 154,156 84,126 10,86 Z" fill="url(#wd-brush-pat)"/>' +
          '<path d="M 12,86 C 85,126 155,156 238,172 C 294,182 346,186 380,188 M 480,188 C 514,186 566,182 622,172 C 705,156 775,126 848,86" fill="none" stroke="rgba(130,165,205,0.22)" stroke-width="1.2"/>' +
        '</g>' +
        '<g id="wd-pct-hit" data-nodrag="1" style="cursor:ew-resize;touch-action:none;">' +
          '<path d="M 380,154 C 380,151 382,150 386,150.5 C 414,155 446,155 474,150.5 C 478,150 480,151 480,154 L 476,192 C 446,185 414,185 384,192 Z" fill="#0b131f" stroke="#060a12" stroke-width="1.5"/>' +
          '<text id="wd-pct-txt" x="430" y="177" text-anchor="middle" font-size="17" font-weight="500" fill="#3ecaff" style="letter-spacing:0.04em;">0%</text>' +
        '</g>' +
        '<g filter="url(#wd-plate-shadow)">' +
          '<path d="M 10,230 C 64,242 118,252 170,248 C 254,238 336,210 388,198 C 414,192 446,192 472,198 C 524,210 606,238 690,248 C 742,252 796,242 850,230 L 850,294 C 760,305 645,332 545,358 C 495,371 462,378 430,378 C 398,378 365,371 315,358 C 215,332 100,305 10,294 Z" fill="url(#wd-mid-steel)"/>' +
          '<path d="M 10,230 C 64,242 118,252 170,248 C 254,238 336,210 388,198 C 414,192 446,192 472,198 C 524,210 606,238 690,248 C 742,252 796,242 850,230 L 850,294 C 760,305 645,332 545,358 C 495,371 462,378 430,378 C 398,378 365,371 315,358 C 215,332 100,305 10,294 Z" fill="url(#wd-brush-pat)"/>' +
          '<path d="M 12,231 C 64,243 118,253 170,249 C 254,239 336,211 388,199 C 414,193 446,193 472,199 C 524,211 606,239 690,249 C 742,253 796,243 848,231" fill="none" stroke="rgba(155,192,235,0.28)" stroke-width="1.4"/>' +
        '</g>' +
        '<g transform="translate(38, 36)" pointer-events="none">' +
          '<polygon points="14,0 27,7.5 14,15" fill="#f7dc2e"/><polygon points="27,7.5 27,22.5 14,15" fill="#ff366c"/><polygon points="27,22.5 14,30 14,15" fill="#9132ff"/><polygon points="14,30 1,22.5 14,15" fill="#00b4ff"/><polygon points="1,22.5 1,7.5 14,15" fill="#00e6a8"/><polygon points="1,7.5 14,0 14,15" fill="#3284ff"/>' +
          '<text x="38" y="20.5" font-size="14.2" font-weight="600" fill="#eef3fa" style="letter-spacing:0.26em;">POLYVERSE</text>' +
        '</g>' +
        '<g filter="url(#wd-brush-logo)" fill="#f3f7fc" transform="translate(430, 86) scale(0.84) translate(-438, -86)" pointer-events="none">' +
          '<path d="M 332,68 L 341,65 L 339,105 L 354,75 L 362,74 L 360,104 L 383,52 L 390,56 L 365,117 L 355,116 L 355,90 L 341,116 L 331,114 Z"/>' +
          '<path d="M 396,67 L 405,64 L 397,114 L 388,113 Z"/>' +
          '<path d="M 416,71 L 424,68 L 417,104 C 433,99 447,87 449,77 C 451,70 441,68 424,71 L 427,63 C 449,59 462,65 459,79 C 454,97 432,113 409,116 L 406,109 Z"/>' +
          '<path d="M 468,69 L 502,60 L 503,68 L 476,75 L 473,84 L 497,80 L 497,88 L 470,93 L 467,105 L 498,100 L 499,109 L 457,116 Z"/>' +
          '<path d="M 513,68 C 527,62 544,60 551,65 C 556,69 554,78 545,84 C 540,87 535,89 529,90 L 551,123 L 543,126 L 519,93 L 512,115 L 503,113 Z M 521,84 C 533,81 543,76 544,72 C 544,69 535,69 523,73 Z"/>' +
        '</g>' +
        '<g transform="translate(822, 38)" fill="#e8eef7" pointer-events="none">' +
          '<text x="0" y="16" text-anchor="end" textLength="76" lengthAdjust="spacingAndGlyphs" font-size="16.5" font-weight="900" style="font-family:\'Oswald\',Impact,sans-serif;">INFECTED</text>' +
          '<text x="0" y="31" text-anchor="end" textLength="76" lengthAdjust="spacingAndGlyphs" font-size="15.5" font-weight="900" style="font-family:\'Oswald\',Impact,sans-serif;">MUSHROOM</text>' +
        '</g>' +
        '<text x="366" y="314" text-anchor="end" font-size="12" font-weight="500" fill="#6d7c90">20Hz</text>' +
        '<text x="494" y="314" text-anchor="start" font-size="12" font-weight="500" fill="#6d7c90">20kHz</text>' +
        '<text x="430" y="348" text-anchor="middle" font-size="12.5" font-weight="500" fill="#8b99ad" style="letter-spacing:0.12em;">LOW BYPASS</text>' +
        '<g id="wd-lb" data-nodrag="1" filter="url(#wd-knob-shadow)" style="cursor:ns-resize;touch-action:none;">' +
          '<circle cx="430" cy="274" r="50" fill="#0b1019"/>' +
          '<circle cx="430" cy="274" r="48.2" fill="url(#wd-knob-bezel)"/>' +
          '<circle cx="430" cy="274" r="47.5" fill="none" stroke="rgba(180,210,245,0.22)" stroke-width="1"/>' +
          '<circle cx="430" cy="274" r="41.5" fill="url(#wd-knob-screen)" stroke="#090e17" stroke-width="1.6"/>' +
          '<path d="' + wdArc(135, 405, 32.5) + '" fill="none" stroke="#2d3c4f" stroke-width="3.6" stroke-linecap="round"/>' +
          '<path id="wd-lb-arc" d="' + wdArc(135, 138, 32.5) + '" fill="none" stroke="#24c2ff" stroke-width="3.8" stroke-linecap="round" filter="url(#wd-cyan-glow)"/>' +
          '<line id="wd-lb-tip" x1="430" y1="274" x2="430" y2="274" stroke="#7ae4ff" stroke-width="2.4" stroke-linecap="round"/>' +
          '<text id="wd-lb-txt" x="430" y="279" text-anchor="middle" font-size="14.5" font-weight="500" fill="#3ecaff">20 Hz</text>' +
        '</g>' +
        '<g id="wd-mono" data-nodrag="1" style="cursor:pointer;">' +
          '<circle cx="48" cy="342" r="19" fill="#0b1018" stroke="#243042" stroke-width="1.2"/>' +
          '<circle id="wd-m-r1" cx="48" cy="342" r="14.5" fill="#141c28" stroke="#3c4a5e" stroke-width="1.5"/>' +
          '<circle id="wd-m-r2" cx="48" cy="342" r="9.8" fill="none" stroke="#4a5a70" stroke-width="1.4"/>' +
          '<circle id="wd-m-dot" cx="48" cy="342" r="5.2" fill="#2b3647"/>' +
          '<text id="wd-m-txt" x="76" y="347" font-size="13.5" font-weight="500" fill="#6c7b90" style="letter-spacing:0.09em;">MONO</text>' +
        '</g>' +
        '<text x="779" y="346" text-anchor="end" font-size="11.5" font-weight="500" fill="#68778c">v2.0.0</text>' +
        '<g id="wd-pwr" data-nodrag="1" style="cursor:pointer;">' +
          '<circle cx="810" cy="342" r="19" fill="#0a1019" stroke="#222e40" stroke-width="1.2"/>' +
          '<circle id="wd-p-halo" cx="810" cy="342" r="17" fill="url(#wd-power-halo)"/>' +
          '<g id="wd-p-ico" transform="translate(799, 331)" fill="none" stroke="#2bc6ff" stroke-width="2.3" stroke-linecap="round" filter="url(#wd-cyan-glow)">' +
            '<line x1="11" y1="3" x2="11" y2="11"/><path d="M 6.2 6.2 A 7.4 7.4 0 1 0 15.8 6.2"/>' +
          '</g>' +
        '</g>' +
        '<rect x="0" y="0" width="11" height="390" fill="url(#wd-side-rail-l)"/>' +
        '<rect x="849" y="0" width="11" height="390" fill="url(#wd-side-rail-r)"/>' +
        '<line x1="11" y1="0.8" x2="849" y2="0.8" stroke="rgba(200,220,248,0.16)" stroke-width="1.2"/>' +
        '<rect x="0.75" y="0.75" width="858.5" height="388.5" fill="none" stroke="#080c13" stroke-width="1.5"/>' +
      '</svg>';
    document.body.appendChild(eWD);
    makeDraggable(eWD, document.getElementById('wd-drag'));
    bindCloseBtn(eWD, function(){ closePluginWindow('wider', false); });

    function renderWiderUI(){
      var amt = (typeof P === 'object' && P) ? Math.max(0, Math.min(200, Number(P.micWider)||0)) : 0;
      var hz = (typeof P === 'object' && P && P._widerLowHz) ? Math.max(20, Math.min(20000, Number(P._widerLowHz)||20)) : 20;
      var mono = (typeof P === 'object' && P) ? Boolean(P._widerMono) : false;
      var byp = (typeof P === 'object' && P) ? Boolean(P._widerBypass) : false;
      var act = !byp && !mono;
      var cnt = act ? Math.round((amt / 200) * WD_SLATS) : 0;
      for(var i = 0; i < WD_SLATS + WD_EXTRA; i++){
        var isH1 = act && cnt > 0 && i === cnt + 1;
        var isH2 = act && cnt > 0 && i === cnt;
        var isGap = act && cnt > 0 && i === cnt - 1;
        var isLit = act && i < cnt - 1;
        var col = isH1 ? '#f3fbff' : (isH2 ? '#a9e2ff' : (isGap ? '#0c1624' : (isLit ? 'url(#wd-slat-cyan)' : 'url(#wd-slat-off)')));
        var sw = isH1 ? '3.2' : (isH2 ? '2.9' : '2.65');
        var lL = document.getElementById('wd-sl-L-'+i), lR = document.getElementById('wd-sl-R-'+i);
        if(lL){ lL.setAttribute('stroke', col); lL.setAttribute('stroke-width', sw); }
        if(lR){ lR.setAttribute('stroke', col); lR.setAttribute('stroke-width', sw); }
      }
      var gL = document.getElementById('wd-glow-L'), gR = document.getElementById('wd-glow-R');
      if(gL && gR){
        if(act && cnt > 0){
          var lx = 372 - (cnt + 1) * 9.45, rx = 488 + (cnt + 1) * 9.45;
          gL.setAttribute('x1', lx.toFixed(2)); gL.setAttribute('x2', (lx+108).toFixed(2)); gL.setAttribute('opacity', '0.52');
          gR.setAttribute('x1', rx.toFixed(2)); gR.setAttribute('x2', (rx-108).toFixed(2)); gR.setAttribute('opacity', '0.52');
        } else { gL.setAttribute('opacity', '0'); gR.setAttribute('opacity', '0'); }
      }
      var pt = document.getElementById('wd-pct-txt');
      if(pt){ pt.textContent = mono ? 'MONO' : (Math.round(amt) + '%'); pt.setAttribute('fill', act ? '#3ecaff' : '#5e7087'); }
      var endA = 135 + wdHzToNorm(hz) * 270;
      var lbArc = document.getElementById('wd-lb-arc'), lbTip = document.getElementById('wd-lb-tip'), lbTxt = document.getElementById('wd-lb-txt');
      if(lbArc){ lbArc.setAttribute('d', wdArc(135, Math.max(138, endA), 32.5)); lbArc.setAttribute('stroke', byp ? '#4c5e76' : '#24c2ff'); }
      if(lbTip){ var ti = wdPolar(endA, 26), to = wdPolar(endA, 33); lbTip.setAttribute('x1', ti.x.toFixed(1)); lbTip.setAttribute('y1', ti.y.toFixed(1)); lbTip.setAttribute('x2', to.x.toFixed(1)); lbTip.setAttribute('y2', to.y.toFixed(1)); lbTip.setAttribute('stroke', byp ? '#5f728b' : '#7ae4ff'); }
      if(lbTxt){ lbTxt.textContent = wdFmtHz(hz); lbTxt.setAttribute('fill', byp ? '#66778f' : '#3ecaff'); }
      var mr1 = document.getElementById('wd-m-r1'), mr2 = document.getElementById('wd-m-r2'), md = document.getElementById('wd-m-dot'), mt = document.getElementById('wd-m-txt');
      if(mr1) mr1.setAttribute('stroke', mono ? '#32c8ff' : '#3c4a5e');
      if(mr2) mr2.setAttribute('stroke', mono ? '#5cdbff' : '#4a5a70');
      if(md) md.setAttribute('fill', mono ? '#2cc4ff' : '#2b3647');
      if(mt) mt.setAttribute('fill', mono ? '#4bd2ff' : '#6c7b90');
      var ph = document.getElementById('wd-p-halo'), pi = document.getElementById('wd-p-ico');
      if(ph) ph.setAttribute('opacity', byp ? '0' : '1');
      if(pi) pi.setAttribute('stroke', byp ? '#4a5b73' : '#2bc6ff');
    }
    var wdSvg = document.getElementById('wd-svg');
    function wdSetFromClientX(cx){
      var r = wdSvg.getBoundingClientRect();
      var dist = Math.abs(cx - (r.left + r.width * 0.5));
      var norm = Math.max(0, Math.min(1, (dist - r.width * 0.055) / (r.width * 0.413)));
      if(typeof P === 'object' && P){ P.micWider = Math.round(norm * 200); P._widerBypass = false; }
      commitLive(true);
    }
    ['wd-wing', 'wd-pct-hit'].forEach(function(id){
      var el = document.getElementById(id), dr = false, lt = 0;
      el.addEventListener('pointerdown', function(e){
        e.preventDefault(); e.stopPropagation();
        var now = Date.now(); if(now - lt < 310){ lt = 0; if(P){ P.micWider = 100; } commitLive(true); return; } lt = now;
        dr = true; try{ el.setPointerCapture(e.pointerId); }catch(_){} wdSetFromClientX(e.clientX);
      });
      el.addEventListener('pointermove', function(e){ if(dr) wdSetFromClientX(e.clientX); });
      el.addEventListener('pointerup', function(){ dr = false; });
      el.addEventListener('pointercancel', function(){ dr = false; });
    });
    (function(){
      var el = document.getElementById('wd-lb'), dr = false, sy = 0, sx = 0, sn = 0, lt = 0;
      el.addEventListener('pointerdown', function(e){
        e.preventDefault(); e.stopPropagation();
        var now = Date.now(); if(now - lt < 310){ lt = 0; if(P){ P._widerLowHz = 432; } commitLive(true); return; } lt = now;
        dr = true; sy = e.clientY; sx = e.clientX; sn = wdHzToNorm((P && P._widerLowHz) || 20);
        try{ el.setPointerCapture(e.pointerId); }catch(_){}
      });
      el.addEventListener('pointermove', function(e){
        if(!dr) return;
        var nn = Math.max(0, Math.min(1, sn + ((sy - e.clientY) + (e.clientX - sx) * 0.35) / 185));
        if(P) P._widerLowHz = wdNormToHz(nn);
        commitLive(true);
      });
      el.addEventListener('pointerup', function(){ dr = false; });
      el.addEventListener('pointercancel', function(){ dr = false; });
    })();
    (function(){
      var bindSvgTap = function(id, fn){
        var el = document.getElementById(id);
        if(!el) return;
        var lastAt = 0;
        var run = function(e){
          if(e){ try{ e.preventDefault(); e.stopPropagation(); }catch(_){} }
          var now = Date.now();
          if(now - lastAt < 220) return;
          lastAt = now;
          fn();
        };
        el.addEventListener('pointerup', run);
        el.addEventListener('click', run);
      };
      bindSvgTap('wd-mono', function(){ if(typeof P === 'object' && P){ P._widerMono = !P._widerMono; if(P._widerMono){ P._widerBypass = false; } commitLive(true, true); } });
      bindSvgTap('wd-pwr', function(){ if(typeof P === 'object' && P){ P._widerBypass = !P._widerBypass; if(P._widerBypass){ P._widerMono = false; } else if(!(Number(P.micWider) > 0)){ P.micWider = 100; } commitLive(true, true); } });
    })();

    // =========================================================================
    // 2. IMAGE-LINE EFFECTOR (#vst-effector) — ALL 12 MODES + 9 TEMPOS
    // =========================================================================
    var EF_MODES = [
      { id:0, lbl:'DISTORT', svg:'<path d="M14.2 1.8L6.8 11h5l-2.2 7.2 7.6-9.4h-5l2-7z" fill="currentColor"/>' },
      { id:1, lbl:'LO-FI', svg:'<path d="M2 10h3.5V7H9V4h4v12h3.5v-3H20v-3h6" stroke="currentColor" stroke-width="1.9" fill="none"/>' },
      { id:2, lbl:'FLANGER', svg:'<path d="M3 5 C7 1,10 1,13 5 C16 9,19 9,23 5 M3 10 C7 6,10 6,13 10 C16 14,19 14,23 10 M3 15 C7 11,10 11,13 15 C16 19,19 19,23 15" stroke="currentColor" stroke-width="1.6" fill="none" stroke-linecap="round"/>' },
      { id:3, lbl:'PHASER', svg:'<path d="M5 17 C5 4,9 4,9.5 14 C10 4,14 4,14 14 C14.5 4,18 4,18.5 14 C19 4,23 4,23 17" stroke="currentColor" stroke-width="1.65" fill="none" stroke-linecap="round"/>' },
      { id:4, lbl:'FILTER', svg:'<path d="M5 2.5v14.5h18.5" stroke="currentColor" stroke-width="1.3" opacity="0.6" fill="none"/><path d="M5 9.5h5.8c1.5 0 2.5-5.4 3.8-5.4 1.5 0 2.4 12 6.8 12.6" stroke="currentColor" stroke-width="1.85" fill="none" stroke-linecap="round"/>' },
      { id:5, lbl:'DELAY', svg:'<circle cx="14" cy="10" r="7.5" stroke="currentColor" stroke-width="1.8" fill="none"/><path d="M14 4.2V10l4.2 2.8" stroke="currentColor" stroke-width="1.8" fill="none" stroke-linecap="round"/>' },
      { id:6, lbl:'REVERB', svg:'<circle cx="14" cy="10" r="2.2" fill="currentColor"/><path d="M10.2 6.6a4.8 4.8 0 000 6.8M17.8 6.6a4.8 4.8 0 010 6.8M7.2 4.2a8.2 8.2 0 000 11.6M20.8 4.2a8.2 8.2 0 010 11.6" stroke="currentColor" stroke-width="1.5" fill="none" stroke-linecap="round"/>' },
      { id:7, lbl:'STEREO', svg:'<circle cx="10.8" cy="10" r="6.2" stroke="currentColor" stroke-width="1.75" fill="none"/><circle cx="17.2" cy="10" r="6.2" stroke="currentColor" stroke-width="1.75" fill="none"/>' },
      { id:8, lbl:'TRANS', svg:'<path d="M4.5 16.2C4.8 7.5 9 3.8 13.8 3.8c-2 4.2-1 10.2 8.8 12.4H4.5z" stroke="currentColor" stroke-width="1.7" fill="none" stroke-linejoin="round"/>' },
      { id:9, lbl:'GRAIN', svg:'<rect x="4" y="9" width="3" height="3" fill="currentColor"/><rect x="8.2" y="5.8" width="3" height="3" fill="currentColor"/><rect x="8.2" y="11" width="3" height="3" fill="currentColor"/><rect x="12.4" y="3.5" width="3.5" height="3.5" fill="currentColor"/><rect x="12.4" y="8.8" width="3.5" height="3.5" fill="currentColor"/><rect x="12.4" y="14" width="3" height="3" fill="currentColor"/><rect x="17.2" y="6.8" width="3" height="3" fill="currentColor"/><rect x="17.2" y="11.5" width="3" height="3" fill="currentColor"/>' },
      { id:10, lbl:'VOX', svg:'<path d="M3.5 9.8c3.2-4.8 7.2-4.6 10.5-2.1 3.3-2.5 7.3-2.7 10.5 2.1-3.2 5.2-7.2 6.4-10.5 6.4S6.7 15 3.5 9.8z" fill="currentColor"/><ellipse cx="14" cy="10.2" rx="4.6" ry="1.7" fill="#2d3136"/>' },
      { id:11, lbl:'RING', svg:'<circle cx="14" cy="10" r="7.2" stroke="currentColor" stroke-width="1.8" fill="none"/><path d="M10.8 6.8l6.4 6.4M17.2 6.8l-6.4 6.4" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>' }
    ];
    var EF_TEMPOS = ['8/1','4/1','2/1','1/1','1/2','1/4','1/4T','1/8','1/8T'];
    var eEF = document.createElement('div'); eEF.id = 'vst-effector'; eEF.className = 'lvst';
    function mkFlKnobHtml(id, lbl, small, ptrCol){
      var sz = small ? 34 : 44, cx = sz/2, r = small ? 11.5 : 14.2, ticks = '';
      if(!small){
        for(var ti = 0; ti < 11; ti++){
          var a = ((-135 + ti * 27) - 90) * Math.PI / 180;
          ticks += '<line x1="'+(cx+Math.cos(a)*(r+3.5)).toFixed(1)+'" y1="'+(cx+Math.sin(a)*(r+3.5)).toFixed(1)+'" x2="'+(cx+Math.cos(a)*(r+6)).toFixed(1)+'" y2="'+(cx+Math.sin(a)*(r+6)).toFixed(1)+'" stroke="#6b727a" stroke-width="1.3" stroke-linecap="round"/>';
        }
      }
      return '<div style="display:flex;flex-direction:column;align-items:center;">' +
        '<div id="'+id+'" data-nodrag="1" style="width:'+sz+'px;height:'+sz+'px;cursor:ns-resize;touch-action:none;">' +
          '<svg width="'+sz+'" height="'+sz+'" viewBox="0 0 '+sz+' '+sz+'" style="display:block;overflow:visible;">' +
            ticks +
            '<circle cx="'+cx+'" cy="'+(cx+1.6)+'" r="'+(r+2.8)+'" fill="rgba(0,0,0,0.52)"/>' +
            '<circle cx="'+cx+'" cy="'+cx+'" r="'+(r+2.4)+'" fill="#24272b" stroke="#6c737b" stroke-width="1.5"/>' +
            '<circle cx="'+cx+'" cy="'+cx+'" r="'+r+'" fill="'+(small?'#464b51':'#5e646b')+'" stroke="#1b1e21" stroke-width="1.1"/>' +
            '<g class="fl-ptr" transform="rotate(0 '+cx+' '+cx+')"><line x1="'+cx+'" y1="'+(cx-1.2)+'" x2="'+cx+'" y2="'+(cx-r+1.6)+'" stroke="'+(ptrCol||'#ff9f00')+'" stroke-width="'+(small?1.7:2.1)+'" stroke-linecap="round"/></g>' +
          '</svg>' +
        '</div>' +
        '<span style="margin-top:2px;font-family:\'Oswald\',\'Arial Narrow\',sans-serif;font-size:'+(small?8.5:9.5)+'px;font-weight:600;letter-spacing:0.05em;color:'+(small?'#cdd3d9':'#8b929b')+';">'+lbl+'</span>' +
      '</div>';
    }
    function mkEfMeter(id){
      var s = '<div class="ef-meter" id="'+id+'">';
      for(var row = 0; row < 2; row++){
        s += '<div class="ef-mrow">';
        for(var k = 0; k < 14; k++) s += '<span class="ef-led" data-idx="'+k+'"></span>';
        s += '</div>';
      }
      return s + '</div>';
    }
    var efCellsHtml = ''; for(var ci = 0; ci < 81; ci++) efCellsHtml += '<div class="ef-cell" data-ci="'+ci+'"></div>';
    var efTBtnHtml = EF_TEMPOS.map(function(t, i){ return '<button type="button" class="ef-tbtn" data-t="'+i+'">'+t+'</button>'; }).join('');
    var efModeHtml = EF_MODES.map(function(m){
      return '<button type="button" class="ef-mbtn" data-m="'+m.id+'"><svg width="24" height="17" viewBox="0 0 28 20">'+m.svg+'</svg><span>'+m.lbl+'</span></button>';
    }).join('');
    eEF.innerHTML =
      '<button type="button" class="lvst-x" id="ef-cls">×</button>' +
      '<div class="ef-hdr" id="ef-hdr">' +
        mkFlKnobHtml('ef-k-in','GAIN',true,'#bcc3cb') +
        mkEfMeter('ef-m-in') +
        '<div style="text-align:center;line-height:1;padding:0 3px;"><div style="font-family:\'Oswald\',Impact,sans-serif;font-size:20px;font-weight:700;color:#e2e5e8;letter-spacing:0.03em;text-shadow:0 1px 2px rgba(0,0,0,0.72);">EFFECTOR</div><div style="font-family:\'Oswald\',sans-serif;font-size:11px;font-weight:500;letter-spacing:0.14em;color:#e8b948;margin-top:2px;">FX MODULE</div></div>' +
        mkEfMeter('ef-m-out') +
        mkFlKnobHtml('ef-k-out','GAIN',true,'#bcc3cb') +
      '</div>' +
      '<div class="ef-mid">' +
        '<div class="ef-col" style="border-right:1px solid #212428;">' +
          mkFlKnobHtml('ef-k-x','X PARAM',false,'#ff9f00') +
          mkFlKnobHtml('ef-k-y','Y PARAM',false,'#ff9f00') +
          '<div style="display:flex;flex-direction:column;align-items:center;">' +
            '<button type="button" id="ef-byp" style="width:36px;height:36px;border-radius:50%;border:2px solid #1a1d20;background:conic-gradient(from 35deg,#d7dce0,#8a9096,#f0f4f7,#7c8288,#c8ced4,#878d93,#d7dce0);display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;box-shadow:0 2px 5px rgba(0,0,0,0.72);">' +
              '<span style="width:17px;height:17px;border-radius:50%;background:#17191c;display:flex;align-items:center;justify-content:center;"><span id="ef-byp-dot" style="width:12px;height:12px;border-radius:50%;display:block;background:radial-gradient(circle at 36% 32%,#ffa830,#ff5a00 66%,#bd2d00);box-shadow:0 0 8px rgba(255,95,0,0.88);"></span></span>' +
            '</button>' +
            '<span style="margin-top:2px;font-family:\'Oswald\',sans-serif;font-size:9.5px;font-weight:600;color:#8b929b;">BYPASS</span>' +
          '</div>' +
          mkFlKnobHtml('ef-k-mix','DRY/WET',false,'#ff9f00') +
        '</div>' +
        '<div class="ef-well">' +
          '<div class="ef-pad" id="ef-pad" data-nodrag="1">' +
            efCellsHtml +
            '<div id="ef-ch-v" style="pointer-events:none;position:absolute;top:0;bottom:0;width:1.2px;background:#e59d0e;left:50%;"></div>' +
            '<div id="ef-ch-h" style="pointer-events:none;position:absolute;left:0;right:0;height:1.2px;background:#e59d0e;top:50%;"></div>' +
          '</div>' +
          '<div class="ef-tcol" id="ef-tcol">' + efTBtnHtml + '</div>' +
        '</div>' +
        '<div class="ef-col" style="border-left:1px solid #212428;">' +
          mkFlKnobHtml('ef-k-xm','X MOD',false,'#ff9f00') +
          mkFlKnobHtml('ef-k-ym','Y MOD',false,'#ff9f00') +
          '<div id="ef-waves" style="display:flex;flex-direction:column;width:32px;border:1px solid #1b1e22;border-radius:2px;overflow:hidden;">' +
            '<button type="button" data-w="sine" style="height:18px;border:none;background:#3a4047;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;"><svg width="20" height="12" viewBox="0 0 26 18" fill="none"><path d="M5 10 Q9 3 13 10 T21 10" stroke="#ffd230" stroke-width="1.7" stroke-linecap="round"/></svg></button>' +
            '<button type="button" data-w="saw" style="height:18px;border:none;border-top:1px solid #1c1f23;background:#2c3035;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;"><svg width="20" height="12" viewBox="0 0 26 18" fill="none"><path d="M6 14 L6 5 L20 14" stroke="#737c86" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></button>' +
            '<button type="button" data-w="square" style="height:18px;border:none;border-top:1px solid #1c1f23;background:#2c3035;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;"><svg width="20" height="12" viewBox="0 0 26 18" fill="none"><path d="M5 13 L5 6 L13 6 L13 13 L21 13 L21 6" stroke="#737c86" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg></button>' +
          '</div>' +
          mkFlKnobHtml('ef-k-bpm','TEMPO',false,'#ff9f00') +
        '</div>' +
      '</div>' +
      '<div class="ef-grid" id="ef-modes">' + efModeHtml + '</div>';
    document.body.appendChild(eEF);
    makeDraggable(eEF, document.getElementById('ef-hdr'));
    bindCloseBtn(eEF, function(){ closePluginWindow('effector', false); });

    var efTrail = [[6,2],[5,3],[4,4],[3,5]];
    var efInGain = 0, efOutGain = 0, efXMod = 0, efYMod = 0, efBpm = 128, efWave = 'sine';
    function setFlPtr(id, val, min, max, small){
      var el = document.getElementById(id); if(!el) return;
      var cx = small ? 17 : 22;
      var norm = (Math.max(min, Math.min(max, val)) - min) / Math.max(1e-6, max - min);
      var ptr = el.querySelector('.fl-ptr');
      if(ptr) ptr.setAttribute('transform', 'rotate('+(-135 + norm*270).toFixed(1)+' '+cx+' '+cx+')');
    }
    bindKnobDrag(document.getElementById('ef-k-in'), { min:-18, max:18, def:0, step:0.5, get:function(){return efInGain;}, set:function(v){efInGain=v;} });
    bindKnobDrag(document.getElementById('ef-k-out'), { min:-18, max:18, def:0, step:0.5, get:function(){return efOutGain;}, set:function(v){efOutGain=v;} });
    bindKnobDrag(document.getElementById('ef-k-x'), { min:0, max:1, def:0.5, step:0.01, get:function(){return liveCfg.effector.x!==undefined?liveCfg.effector.x:0.5;}, set:function(v){liveCfg.effector.on=true;liveCfg.effector.bypass=false;liveCfg.effector.x=v;} });
    bindKnobDrag(document.getElementById('ef-k-y'), { min:0, max:1, def:0.5, step:0.01, get:function(){return liveCfg.effector.y!==undefined?liveCfg.effector.y:0.5;}, set:function(v){liveCfg.effector.on=true;liveCfg.effector.bypass=false;liveCfg.effector.y=v;} });
    bindKnobDrag(document.getElementById('ef-k-mix'), { min:0, max:1, def:0.85, step:0.01, get:function(){return liveCfg.effector.mix!==undefined?liveCfg.effector.mix:1;}, set:function(v){liveCfg.effector.on=true;liveCfg.effector.mix=v;} });
    bindKnobDrag(document.getElementById('ef-k-xm'), { min:-1, max:1, def:0, step:0.02, get:function(){return efXMod;}, set:function(v){efXMod=v;} });
    bindKnobDrag(document.getElementById('ef-k-ym'), { min:-1, max:1, def:0, step:0.02, get:function(){return efYMod;}, set:function(v){efYMod=v;} });
    bindKnobDrag(document.getElementById('ef-k-bpm'), { min:60, max:200, def:128, step:1, get:function(){return efBpm;}, set:function(v){efBpm=v;} });
    document.getElementById('ef-byp').onclick = function(){ liveCfg.effector.bypass = !liveCfg.effector.bypass; liveCfg.effector.on = !liveCfg.effector.bypass; commitLive(false, true); };
    eEF.querySelectorAll('#ef-modes .ef-mbtn').forEach(function(b){
      b.onclick = function(){ liveCfg.effector.on = true; liveCfg.effector.bypass = false; liveCfg.effector.mode = Number(b.getAttribute('data-m')); commitLive(); };
    });
    eEF.querySelectorAll('#ef-tcol .ef-tbtn').forEach(function(b){
      b.onclick = function(){ liveCfg.effector.on = true; liveCfg.effector.tempo = Number(b.getAttribute('data-t')); commitLive(); };
    });
    eEF.querySelectorAll('#ef-waves button').forEach(function(b){
      b.onclick = function(){ efWave = b.getAttribute('data-w'); syncAllPluginUIs(); };
    });
    (function(){
      var pad = document.getElementById('ef-pad'), dr = false;
      function upd(e){
        var r = pad.getBoundingClientRect();
        var nx = Math.max(0, Math.min(1, (e.clientX - r.left) / r.width));
        var ny = Math.max(0, Math.min(1, 1 - (e.clientY - r.top) / r.height));
        var c = Math.min(8, Math.max(0, Math.round(nx * 8))), rw = Math.min(8, Math.max(0, Math.round((1 - ny) * 8)));
        if(!efTrail.length || efTrail[0][0] !== c || efTrail[0][1] !== rw){
          efTrail = [[c, rw]].concat(efTrail.filter(function(p){ return !(p[0]===c && p[1]===rw); })).slice(0, 8);
        }
        liveCfg.effector.on = true; liveCfg.effector.bypass = false; liveCfg.effector.x = nx; liveCfg.effector.y = ny;
        commitLive();
      }
      pad.addEventListener('pointerdown', function(e){ e.preventDefault(); dr = true; try{pad.setPointerCapture(e.pointerId);}catch(_){} upd(e); });
      pad.addEventListener('pointermove', function(e){ if(dr) upd(e); });
      pad.addEventListener('pointerup', function(){ dr = false; });
      pad.addEventListener('pointercancel', function(){ dr = false; });
    })();

    function renderEffectorUI(){
      var ef = liveCfg.effector || {};
      var ex = ef.x !== undefined ? ef.x : 0.5, ey = ef.y !== undefined ? ef.y : 0.5;
      var ac = Math.min(8, Math.max(0, Math.round(ex * 8))), ar = Math.min(8, Math.max(0, Math.round((1 - ey) * 8)));
      eEF.querySelectorAll('.ef-cell').forEach(function(cell){
        var ci = Number(cell.getAttribute('data-ci')), c = ci % 9, rw = Math.floor(ci / 9);
        if(c === ac && rw === ar){ cell.style.background = '#ffab00'; }
        else {
          var ti = -1; for(var j = 0; j < efTrail.length; j++){ if(efTrail[j][0]===c && efTrail[j][1]===rw){ ti = j; break; } }
          cell.style.background = ti > 0 ? ('rgba(186,134,24,' + Math.max(0.05, 0.44 - ti * 0.06).toFixed(2) + ')') : 'transparent';
        }
      });
      document.getElementById('ef-ch-v').style.left = (((ac + 0.5)/9)*100).toFixed(1) + '%';
      document.getElementById('ef-ch-h').style.top = (((ar + 0.5)/9)*100).toFixed(1) + '%';
      var bypDot = document.getElementById('ef-byp-dot');
      if(bypDot){
        bypDot.style.background = ef.bypass ? 'radial-gradient(circle at 38% 35%,#7c3b16,#3d1906)' : 'radial-gradient(circle at 36% 32%,#ffa830,#ff5a00 66%,#bd2d00)';
        bypDot.style.boxShadow = ef.bypass ? 'none' : '0 0 8px rgba(255,95,0,0.88)';
      }
      var md = ef.mode !== undefined ? Number(ef.mode) : 7;
      eEF.querySelectorAll('#ef-modes .ef-mbtn').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-m')) === md); });
      var tm = ef.tempo !== undefined ? Number(ef.tempo) : 4;
      eEF.querySelectorAll('#ef-tcol .ef-tbtn').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-t')) === tm); });
      eEF.querySelectorAll('#ef-waves button').forEach(function(b){
        var on = b.getAttribute('data-w') === efWave;
        b.style.background = on ? '#3a4047' : '#2c3035';
        var p = b.querySelector('path'); if(p) p.setAttribute('stroke', on ? '#ffd230' : '#737c86');
      });
      setFlPtr('ef-k-in', efInGain, -18, 18, true); setFlPtr('ef-k-out', efOutGain, -18, 18, true);
      setFlPtr('ef-k-x', ex, 0, 1, false); setFlPtr('ef-k-y', ey, 0, 1, false);
      setFlPtr('ef-k-mix', ef.mix !== undefined ? ef.mix : 1, 0, 1, false);
      setFlPtr('ef-k-xm', efXMod, -1, 1, false); setFlPtr('ef-k-ym', efYMod, -1, 1, false); setFlPtr('ef-k-bpm', efBpm, 60, 200, false);
    }

    // =========================================================================
    // 3. KLANGHELM VUMT DELUXE (#vst-vumt) — CREME & BLUE SKINS + LIVE NEEDLES
    // =========================================================================
    var eVU = document.createElement('div'); eVU.id = 'vst-vumt'; eVU.className = 'lvst creme';
    var vuState = { skin:'creme', mode:'VU', cal:-18, matrix:'LR', hold:true, values:true, filtersOn:false, dynOn:false, monoMakerOn:false, hpf:20, lpf:24000, dynFreq:2400, dynDepth:100, mmFreq:80, mmAmt:100 };
    var VU_MARKS = [{v:-20,d:-44,t:'-20',r:0},{v:-10,d:-32,t:'-10',r:0},{v:-7,d:-22,t:'-7',r:0},{v:-5,d:-13,t:'-5',r:0},{v:-3,d:-3,t:'-3',r:0},{v:-2,d:4,t:'-2',r:0},{v:-1,d:11,t:'-1',r:0},{v:0,d:18,t:'0',r:0},{v:1,d:27,t:'+1',r:1},{v:2,d:35,t:'+2',r:1},{v:3,d:43,t:'+3',r:1}];
    function vuPt(deg, rad){ var a = (deg - 90) * Math.PI / 180; return { x: 130 + Math.cos(a)*rad, y: 158 + Math.sin(a)*rad }; }
    function mkVuSvg(side){
      var s0 = vuPt(-44, 104), sZ = vuPt(18, 104), sE = vuPt(43, 104);
      var ticks = VU_MARKS.map(function(m){
        var p1 = vuPt(m.d, 101), p2 = vuPt(m.d, 110.5), pt = vuPt(m.d, 118.5);
        return '<line x1="'+p1.x.toFixed(1)+'" y1="'+p1.y.toFixed(1)+'" x2="'+p2.x.toFixed(1)+'" y2="'+p2.y.toFixed(1)+'" stroke="'+(m.r?'#db221e':'#1e1d1a')+'" stroke-width="'+(m.v===0?1.9:1.2)+'"/>' +
               '<text x="'+pt.x.toFixed(1)+'" y="'+(pt.y+3).toFixed(1)+'" text-anchor="middle" font-size="9" font-weight="'+(m.r||m.v===0?700:600)+'" fill="'+(m.r?'#db221e':'#191816')+'">'+m.t+'</text>';
      }).join('');
      var pcts = [{p:'0',d:-42},{p:'20',d:-31},{p:'40',d:-19},{p:'60',d:-7},{p:'80',d:5},{p:'100',d:18}].map(function(pm){
        var t1 = vuPt(pm.d, 104), t2 = vuPt(pm.d, 99.5), pt = vuPt(pm.d, 92.5);
        return '<line x1="'+t1.x.toFixed(1)+'" y1="'+t1.y.toFixed(1)+'" x2="'+t2.x.toFixed(1)+'" y2="'+t2.y.toFixed(1)+'" stroke="#2a2925" stroke-width="1"/>' +
               '<text x="'+pt.x.toFixed(1)+'" y="'+(pt.y+3).toFixed(1)+'" text-anchor="middle" font-size="6.8" font-weight="600" fill="#2e2d29">'+pm.p+'</text>';
      }).join('');
      return '<div class="vu-mframe"><div class="vu-mface">' +
        '<div class="vu-hood"></div>' +
        '<svg viewBox="0 0 260 126" style="width:100%;height:auto;display:block;">' +
          '<circle cx="242" cy="18" r="4.5" fill="#c8cabf" stroke="#62635c" stroke-width="0.9"/>' +
          '<text x="64" y="23" font-size="9.5" font-weight="600" fill="#2b2a27" text-anchor="middle">VU</text>' +
          '<text x="195" y="23" font-size="9.5" font-weight="700" fill="#cf201c" text-anchor="middle">VU</text>' +
          '<path d="M '+s0.x.toFixed(1)+' '+s0.y.toFixed(1)+' A 104 104 0 0 1 '+sZ.x.toFixed(1)+' '+sZ.y.toFixed(1)+'" fill="none" stroke="#1e1d1a" stroke-width="1.6"/>' +
          '<path d="M '+sZ.x.toFixed(1)+' '+sZ.y.toFixed(1)+' A 104 104 0 0 1 '+sE.x.toFixed(1)+' '+sE.y.toFixed(1)+'" fill="none" stroke="#db221e" stroke-width="4.8"/>' +
          ticks + pcts +
          '<g id="vu-pk-'+side+'" transform="rotate(-44 130 158)"><line x1="130" y1="140" x2="130" y2="47" stroke="#ed9b12" stroke-width="1.6"/></g>' +
          '<g id="vu-nd-'+side+'" transform="rotate(-44 130 158)" style="transition:transform 55ms linear;">' +
            '<line x1="132.4" y1="140" x2="132.4" y2="47" stroke="rgba(0,0,0,0.26)" stroke-width="3.2"/>' +
            '<polygon points="127.8,140 132.2,140 130.75,46 129.25,46" fill="#191917"/>' +
          '</g>' +
        '</svg>' +
        '<div class="vu-dig" id="vu-dl-'+side+'" style="left:6px;">-20.0</div>' +
        '<div class="vu-dig" id="vu-dr-'+side+'" style="right:6px;">-34.2</div>' +
      '</div></div>';
    }
    function mkKhKnob(id, lbl, valTxt, sz, dark){
      var s = sz || 44, cx = s/2 + 4, cy = s/2 + 2, r = s/2 - 4;
      return '<div style="display:flex;flex-direction:column;align-items:center;">' +
        '<span style="font-size:8.5px;font-weight:700;margin-bottom:2px;color:'+(dark?'#d8dcd7':'inherit')+';">'+lbl+'</span>' +
        '<div id="'+id+'" data-nodrag="1" style="width:'+(s+8)+'px;height:'+(s+6)+'px;cursor:ns-resize;touch-action:none;">' +
          '<svg width="'+(s+8)+'" height="'+(s+6)+'" viewBox="0 0 '+(s+8)+' '+(s+6)+'" style="display:block;overflow:visible;">' +
            '<ellipse cx="'+(cx+1.8)+'" cy="'+(cy+4.5)+'" rx="'+r+'" ry="'+(r*0.95)+'" fill="rgba(0,0,0,0.44)"/>' +
            '<circle class="kh-body" cx="'+cx+'" cy="'+cy+'" r="'+r+'" fill="#a89880" stroke="#5b5040" stroke-width="1.2"/>' +
            '<g class="kh-ptr" transform="rotate(0 '+cx+' '+cy+')">' +
              '<rect x="'+(cx-3.8)+'" y="'+(cy-r+1.5)+'" width="7.6" height="'+(r*2-3)+'" rx="2" fill="#bdb099" stroke="#53483a" stroke-width="0.7"/>' +
              '<rect x="'+(cx-1.1)+'" y="'+(cy-r+2)+'" width="2.2" height="'+(r*0.68)+'" rx="0.8" fill="#2f2922"/>' +
            '</g>' +
          '</svg>' +
        '</div>' +
        '<span id="'+id+'-v" style="font-size:11px;font-weight:700;font-variant-numeric:tabular-nums;margin-top:1px;color:'+(dark?'#f0eee6':'inherit')+';">'+valTxt+'</span>' +
      '</div>';
    }
    eVU.innerHTML =
      '<button type="button" class="lvst-x" id="vu-cls">×</button>' +
      '<div class="vu-top" id="vu-hdr">' +
        '<div style="display:flex;align-items:baseline;gap:5px;"><span id="vu-brand" style="font-family:\'Kaushan Script\',Georgia,serif;font-size:18px;">Klanghelm</span><span style="font-size:11.5px;font-weight:800;">VUMT</span></div>' +
        '<div style="display:flex;align-items:center;gap:6px;font-size:9.5px;font-weight:700;"><span>SKIN:</span><button type="button" class="vu-pill" id="vu-skin">creme</button></div>' +
      '</div>' +
      '<div class="vu-sub">' +
        '<span id="vu-fmono" style="cursor:pointer;">● FORCE MONO</span>' +
        '<span id="vu-fval" style="cursor:pointer;">● VALUES</span>' +
        '<span id="vu-fhold" style="cursor:pointer;">● HOLD</span>' +
        '<span>● CH TOOLS</span>' +
      '</div>' +
      '<div class="vu-meters">' + mkVuSvg('L') + mkVuSvg('R') + '</div>' +
      '<div class="vu-mid">' +
        '<div style="display:flex;flex-direction:column;gap:5px;align-items:center;">' +
          '<div style="display:flex;gap:5px;"><button type="button" class="vu-pill" id="vu-type">VU</button><button type="button" class="vu-pill" id="vu-cal">-18.0</button></div>' +
          '<div style="display:flex;gap:4px;"><button type="button" class="vu-kbtn on" id="vu-mat-lr" style="width:26px;height:21px;">LR</button><button type="button" class="vu-kbtn" id="vu-mat-ms" style="width:26px;height:21px;">MS</button></div>' +
        '</div>' +
        mkKhKnob('vu-k-tl','TRIM LEFT','0.0',44,false) +
        '<div style="display:grid;grid-template-columns:repeat(3,auto);gap:5px;align-items:center;">' +
          '<div style="display:flex;flex-direction:column;gap:4px;"><button type="button" class="vu-kbtn" id="vu-polL" style="width:32px;height:26px;">Ø L</button><button type="button" class="vu-kbtn" id="vu-mL" style="width:32px;height:26px;">MUTE<br/>L</button></div>' +
          '<button type="button" class="vu-kbtn on" id="vu-lnk" style="width:32px;height:26px;">LINK</button>' +
          '<div style="display:flex;flex-direction:column;gap:4px;"><button type="button" class="vu-kbtn" id="vu-polR" style="width:32px;height:26px;">Ø R</button><button type="button" class="vu-kbtn" id="vu-mR" style="width:32px;height:26px;">MUTE<br/>R</button></div>' +
        '</div>' +
        mkKhKnob('vu-k-tr','TRIM RIGHT','0.0',44,false) +
        '<div style="display:flex;flex-direction:column;align-items:center;">' +
          '<span style="font-size:8.5px;font-weight:700;margin-bottom:3px;">MONITOR</span>' +
          '<div style="display:grid;grid-template-columns:repeat(3,24px);gap:4px;">' +
            '<button type="button" class="vu-kbtn on" data-mon="stereo" style="height:20px;">LR</button>' +
            '<button type="button" class="vu-kbtn" data-mon="left" style="height:20px;">L</button>' +
            '<button type="button" class="vu-kbtn" data-mon="mono" style="height:20px;">M</button>' +
            '<button type="button" class="vu-kbtn" data-mon="swap" style="height:20px;">RL</button>' +
            '<button type="button" class="vu-kbtn" data-mon="right" style="height:20px;">R</button>' +
            '<button type="button" class="vu-kbtn" data-mon="side" style="height:20px;">S</button>' +
          '</div>' +
        '</div>' +
      '</div>' +
      '<div class="vu-deck">' +
        '<div class="vu-mod"><div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;"><span style="font-size:9.5px;font-weight:700;margin:0 auto;">FILTERS</span><button type="button" id="vu-f-p" style="width:16px;height:16px;border-radius:50%;border:1px solid #1b1d1c;background:#3a3e3c;color:#858a87;font-size:8.5px;padding:0;cursor:pointer;">⏻</button></div><div style="display:flex;justify-content:space-around;">' + mkKhKnob('vu-k-hpf','HPF','20',38,true) + mkKhKnob('vu-k-lpf','LPF','24000',38,true) + '</div></div>' +
        '<div class="vu-mod"><div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;"><span style="font-size:9.5px;font-weight:700;margin:0 auto;">DYN EQ</span><button type="button" id="vu-d-p" style="width:16px;height:16px;border-radius:50%;border:1px solid #1b1d1c;background:#3a3e3c;color:#858a87;font-size:8.5px;padding:0;cursor:pointer;">⏻</button></div><div style="display:flex;justify-content:space-around;">' + mkKhKnob('vu-k-df','FREQ','2400',38,true) + mkKhKnob('vu-k-dd','DEPTH','100',38,true) + '</div></div>' +
        '<div class="vu-mod"><div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:4px;"><span style="font-size:9.5px;font-weight:700;margin:0 auto;">MONO MAKER</span><button type="button" id="vu-mm-p" style="width:16px;height:16px;border-radius:50%;border:1px solid #1b1d1c;background:#3a3e3c;color:#858a87;font-size:8.5px;padding:0;cursor:pointer;">⏻</button></div><div style="display:flex;justify-content:space-around;">' + mkKhKnob('vu-k-mf','FREQ','80',38,true) + mkKhKnob('vu-k-ma','AMOUNT','100',38,true) + '</div></div>' +
      '</div>' +
      '<div class="vu-foot">Vocals</div>';
    document.body.appendChild(eVU);
    makeDraggable(eVU, document.getElementById('vu-hdr'));
    bindCloseBtn(eVU, function(){ closePluginWindow('vumt', false); });
    function setKhKnob(id, val, min, max, sz, txt){
      var el = document.getElementById(id); if(!el) return;
      var cx = sz/2 + 4, cy = sz/2 + 2;
      var n = (Math.max(min, Math.min(max, val)) - min) / Math.max(1e-6, max - min);
      var ptr = el.querySelector('.kh-ptr'); if(ptr) ptr.setAttribute('transform', 'rotate('+(-135 + n*270).toFixed(1)+' '+cx+' '+cy+')');
      var bd = el.querySelector('.kh-body'); if(bd) bd.setAttribute('fill', vuState.skin === 'blue' ? '#891c19' : '#a89880');
      var vt = document.getElementById(id + '-v'); if(vt) vt.textContent = txt;
    }
    bindKnobDrag(document.getElementById('vu-k-tl'), { min:-24, max:24, def:0, step:0.1, get:function(){return liveCfg.vumt.trimL||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimL=v;if(liveCfg.vumt.link)liveCfg.vumt.trimR=v;} });
    bindKnobDrag(document.getElementById('vu-k-tr'), { min:-24, max:24, def:0, step:0.1, get:function(){return liveCfg.vumt.trimR||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimR=v;if(liveCfg.vumt.link)liveCfg.vumt.trimL=v;} });
    bindKnobDrag(document.getElementById('vu-k-hpf'), { min:20, max:500, def:20, step:1, get:function(){return vuState.hpf;}, set:function(v){vuState.hpf=v;} });
    bindKnobDrag(document.getElementById('vu-k-lpf'), { min:2000, max:24000, def:24000, step:50, get:function(){return vuState.lpf;}, set:function(v){vuState.lpf=v;} });
    bindKnobDrag(document.getElementById('vu-k-df'), { min:200, max:8000, def:2400, step:10, get:function(){return vuState.dynFreq;}, set:function(v){vuState.dynFreq=v;} });
    bindKnobDrag(document.getElementById('vu-k-dd'), { min:0, max:100, def:100, step:1, get:function(){return vuState.dynDepth;}, set:function(v){vuState.dynDepth=v;} });
    bindKnobDrag(document.getElementById('vu-k-mf'), { min:20, max:500, def:80, step:1, get:function(){return vuState.mmFreq;}, set:function(v){vuState.mmFreq=v;} });
    bindKnobDrag(document.getElementById('vu-k-ma'), { min:0, max:100, def:100, step:1, get:function(){return vuState.mmAmt;}, set:function(v){vuState.mmAmt=v;} });
    document.getElementById('vu-skin').onclick = function(){ vuState.skin = (vuState.skin === 'creme' ? 'blue' : 'creme'); renderVumtUI(); };
    document.getElementById('vu-type').onclick = function(){ vuState.mode = vuState.mode === 'VU' ? 'RMS' : (vuState.mode === 'RMS' ? 'PPM' : 'VU'); renderVumtUI(); };
    document.getElementById('vu-cal').onclick = function(){ vuState.cal = vuState.cal === -18 ? -14 : (vuState.cal === -14 ? -12 : -18); renderVumtUI(); };
    document.getElementById('vu-polL').onclick = function(){ liveCfg.vumt.on = true; liveCfg.vumt.polL = !liveCfg.vumt.polL; commitLive(); };
    document.getElementById('vu-polR').onclick = function(){ liveCfg.vumt.on = true; liveCfg.vumt.polR = !liveCfg.vumt.polR; commitLive(); };
    document.getElementById('vu-lnk').onclick = function(){ liveCfg.vumt.link = !liveCfg.vumt.link; commitLive(); };
    eVU.querySelectorAll('[data-mon]').forEach(function(b){
      b.onclick = function(){ liveCfg.vumt.on = true; liveCfg.vumt.monitor = b.getAttribute('data-mon'); commitLive(); };
    });
    document.getElementById('vu-f-p').onclick = function(){ vuState.filtersOn = !vuState.filtersOn; renderVumtUI(); };
    document.getElementById('vu-d-p').onclick = function(){ vuState.dynOn = !vuState.dynOn; renderVumtUI(); };
    document.getElementById('vu-mm-p').onclick = function(){ vuState.monoMakerOn = !vuState.monoMakerOn; renderVumtUI(); };
    function renderVumtUI(){
      var v = liveCfg.vumt || {};
      eVU.classList.toggle('creme', vuState.skin === 'creme');
      eVU.classList.toggle('blue', vuState.skin === 'blue');
      document.getElementById('vu-skin').textContent = vuState.skin;
      document.getElementById('vu-brand').style.color = vuState.skin === 'blue' ? '#f2d57c' : '#1b1a17';
      document.getElementById('vu-type').textContent = vuState.mode;
      document.getElementById('vu-cal').textContent = vuState.cal.toFixed(1);
      document.getElementById('vu-polL').classList.toggle('on', !!v.polL);
      document.getElementById('vu-polR').classList.toggle('on', !!v.polR);
      document.getElementById('vu-lnk').classList.toggle('on', !!v.link);
      var mon = v.monitor || 'stereo';
      eVU.querySelectorAll('[data-mon]').forEach(function(b){ b.classList.toggle('on', b.getAttribute('data-mon') === mon); });
      [['vu-f-p',vuState.filtersOn],['vu-d-p',vuState.dynOn],['vu-mm-p',vuState.monoMakerOn]].forEach(function(x){
        var el = document.getElementById(x[0]); if(!el) return;
        el.style.background = x[1] ? '#f6ecc4' : '#3a3e3c'; el.style.color = x[1] ? '#1b1a16' : '#858a87';
        el.style.boxShadow = x[1] ? '0 0 7px rgba(255,240,185,0.9)' : 'none';
      });
      setKhKnob('vu-k-tl', v.trimL||0, -24, 24, 44, (v.trimL||0).toFixed(1));
      setKhKnob('vu-k-tr', v.trimR||0, -24, 24, 44, (v.trimR||0).toFixed(1));
      setKhKnob('vu-k-hpf', vuState.hpf, 20, 500, 38, Math.round(vuState.hpf)+'');
      setKhKnob('vu-k-lpf', vuState.lpf, 2000, 24000, 38, Math.round(vuState.lpf)+'');
      setKhKnob('vu-k-df', vuState.dynFreq, 200, 8000, 38, Math.round(vuState.dynFreq)+'');
      setKhKnob('vu-k-dd', vuState.dynDepth, 0, 100, 38, Math.round(vuState.dynDepth)+'');
      setKhKnob('vu-k-mf', vuState.mmFreq, 20, 500, 38, Math.round(vuState.mmFreq)+'');
      setKhKnob('vu-k-ma', vuState.mmAmt, 0, 100, 38, Math.round(vuState.mmAmt)+'');
    }

    // Live metering callback (drives BOTH VUMT needles AND Effector 14x2 stereo LEDs!)
    function vuDbToDeg(db){
      var v = Math.max(-20, Math.min(3, db));
      for(var i = 0; i < VU_MARKS.length - 1; i++){
        if(v >= VU_MARKS[i].v && v <= VU_MARKS[i+1].v){
          var f = (v - VU_MARKS[i].v) / (VU_MARKS[i+1].v - VU_MARKS[i].v);
          return VU_MARKS[i].d + f * (VU_MARKS[i+1].d - VU_MARKS[i].d);
        }
      }
      return -44;
    }
    var _vuSmL = -20, _vuSmR = -20, _vuPkL = -20, _vuPkR = -20;
    window.__landerTickVumtNeedles = function(db, pk){
      try{
        var base = isFinite(db) ? db : -48;
        var v = liveCfg.vumt || {};
        var tL = Math.max(-20, Math.min(3, base + 14 + (v.trimL || 0) * 0.45));
        var tR = Math.max(-20, Math.min(3, base + 13.6 + (v.trimR || 0) * 0.45));
        _vuSmL += (tL - _vuSmL) * 0.35; _vuSmR += (tR - _vuSmR) * 0.35;
        _vuPkL = Math.max(tL, _vuPkL - 0.35); _vuPkR = Math.max(tR, _vuPkR - 0.35);
        if(eVU.classList.contains('on')){
          var nL = document.getElementById('vu-nd-L'), nR = document.getElementById('vu-nd-R');
          var pL = document.getElementById('vu-pk-L'), pR = document.getElementById('vu-pk-R');
          if(nL) nL.setAttribute('transform', 'rotate('+vuDbToDeg(_vuSmL).toFixed(1)+' 130 158)');
          if(nR) nR.setAttribute('transform', 'rotate('+vuDbToDeg(_vuSmR).toFixed(1)+' 130 158)');
          if(pL) pL.setAttribute('transform', 'rotate('+vuDbToDeg(_vuPkL).toFixed(1)+' 130 158)');
          if(pR) pR.setAttribute('transform', 'rotate('+vuDbToDeg(_vuPkR).toFixed(1)+' 130 158)');
          var dL = document.getElementById('vu-dl-L'), dR = document.getElementById('vu-dl-R');
          if(dL){ dL.textContent = _vuSmL.toFixed(1); dL.style.color = _vuSmL > 0 ? '#cf1c18' : '#1f1f1d'; }
          if(dR){ dR.textContent = _vuSmR.toFixed(1); dR.style.color = _vuSmR > 0 ? '#cf1c18' : '#1f1f1d'; }
        }
        if(eEF.classList.contains('on')){
          var litIn = Math.max(0, Math.min(14, Math.round(((base + 48) / 48) * 14)));
          var litOut = (liveCfg.effector && liveCfg.effector.bypass) ? litIn : Math.max(0, Math.min(14, Math.round(((base + 48 + efOutGain * 0.4) / 48) * 14)));
          [['ef-m-in', litIn], ['ef-m-out', litOut]].forEach(function(pair){
            var box = document.getElementById(pair[0]); if(!box) return;
            box.querySelectorAll('.ef-led').forEach(function(seg){
              var k = Number(seg.getAttribute('data-idx'));
              var on = k < pair[1];
              var col = !on ? '#50565d' : (k >= 12 ? '#ff4d2e' : (k >= 9 ? '#ffaa00' : '#6be35b'));
              seg.style.background = col;
              seg.style.boxShadow = on ? ('0 0 4px ' + col + '88') : 'none';
            });
          });
        }
      }catch(_){}
    };

    // =========================================================================
    // 4. BOZ DIGITAL LABS PANIPULATOR 3 (#vst-panipulator) — OLIVE MILITARY 3D
    // =========================================================================
    var ePN = document.createElement('div'); ePN.id = 'vst-panipulator'; ePN.className = 'lvst';
    var pnPhaseSvg = '<svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"><circle cx="12" cy="12" r="7.4"/><line x1="18.2" y1="5.8" x2="5.8" y2="18.2"/></svg>';
    var pnSwapSvg = '<svg width="20" height="18" viewBox="0 0 24 22" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"><path d="M18 7H6l3.6-3.6M6 7l3.6 3.6"/><path d="M6 15h12l-3.6-3.6M18 15l-3.6 3.6"/></svg>';
    var pnLofiSvg = '<svg width="22" height="15" viewBox="0 0 28 18" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M3 13 L9 6 L19 6 L25 13"/></svg>';
    var pnLinkSvg = '<svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M10 13a4.5 4.5 0 0 0 6.4 0l2.1-2.1a4.5 4.5 0 0 0-6.4-6.4L10.8 5.8"/><path d="M14 11a4.5 4.5 0 0 0-6.4 0l-2.1 2.1a4.5 4.5 0 0 0 6.4 6.4l1.3-1.3"/></svg>';
    var pnLocal = { lofi:false, link:true, law:-6 };
    ePN.innerHTML =
      '<button type="button" class="lvst-x" id="pn-cls">×</button>' +
      '<div class="pn-bar" id="pn-hdr">' +
        '<div style="display:flex;align-items:center;gap:3px;min-width:0;">' +
          '<span class="pn-ico">◀</span><span class="pn-ico">▶</span>' +
          '<span id="pn-preset" style="padding:0 5px;color:#ded9c4;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">Stereo Reference Pass</span>' +
        '</div>' +
        '<div style="display:flex;align-items:center;gap:3px;flex-shrink:0;">' +
          '<span style="padding:0 5px;height:15px;display:inline-flex;align-items:center;border:1px solid #726e5e;background:#191916;color:#e6dfc3;font-size:9px;">100 %</span>' +
          '<span style="width:14px;height:14px;border-radius:50%;border:1px solid #726e5e;background:conic-gradient(from 135deg,#22221d 0 180deg,#cbc5ac 180deg 360deg);"></span>' +
          '<button type="button" id="pn-pwr" style="width:16px;height:15px;border:1px solid #726e5e;background:#eae1be;color:#151512;font-size:9px;font-weight:700;padding:0;cursor:pointer;">⏻</button>' +
        '</div>' +
      '</div>' +
      '<div class="pn-body">' +
        '<div class="pn-grid">' +
          '<div style="display:flex;flex-direction:column;align-items:center;">' +
            '<span style="font-family:\'Black Ops One\',Impact,serif;font-size:14.5px;color:#d6d1bc;letter-spacing:0.06em;margin-bottom:6px;">INPUT</span>' +
            '<div style="display:flex;gap:4px;padding-left:14px;">' +
              '<button type="button" class="pn-btn c-green" id="pn-pl"><span class="pn-cap">'+pnPhaseSvg+'</span></button>' +
              '<button type="button" class="pn-btn c-green" id="pn-swap"><span class="pn-cap">'+pnSwapSvg+'</span></button>' +
              '<button type="button" class="pn-btn c-green" id="pn-pr"><span class="pn-cap">'+pnPhaseSvg+'</span></button>' +
            '</div>' +
            '<div style="display:flex;align-items:center;gap:4px;margin-top:8px;">' +
              '<span class="pn-dymo" style="writing-mode:vertical-rl;transform:rotate(176.5deg);">CHANNEL</span>' +
              '<button type="button" class="pn-btn c-blue on" id="pn-cL"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:20px;">L</span></button>' +
              '<button type="button" class="pn-btn c-blue" id="pn-cS"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:23px;">+</span></button>' +
              '<button type="button" class="pn-btn c-blue on" id="pn-cR"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:20px;">R</span></button>' +
            '</div>' +
          '</div>' +
          '<div style="display:flex;flex-direction:column;align-items:center;">' +
            '<button type="button" class="pn-btn c-red lg" id="pn-mono"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:17px;">MONO</span></button>' +
            '<div style="display:flex;gap:4px;margin-top:7px;">' +
              '<button type="button" class="pn-btn c-teal" id="pn-lofi"><span class="pn-cap">'+pnLofiSvg+'</span></button>' +
              '<button type="button" class="pn-btn c-teal on" id="pn-link"><span class="pn-cap">'+pnLinkSvg+'</span></button>' +
            '</div>' +
            '<span class="pn-dymo" style="margin-top:5px;transform:rotate(-0.8deg);">LOFI</span>' +
          '</div>' +
          '<div style="display:flex;flex-direction:column;align-items:center;">' +
            '<span style="font-family:\'Black Ops One\',Impact,serif;font-size:14.5px;color:#d6d1bc;letter-spacing:0.06em;margin-bottom:6px;">OUTPUT</span>' +
            '<div style="display:flex;align-items:center;gap:4px;">' +
              '<button type="button" class="pn-btn c-purple on" id="pn-oL"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:20px;">L</span></button>' +
              '<button type="button" class="pn-btn c-purple" id="pn-oS"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:23px;">+</span></button>' +
              '<button type="button" class="pn-btn c-purple on" id="pn-oR"><span class="pn-cap" style="font-family:\'Roboto Slab\',Georgia,serif;font-size:20px;">R</span></button>' +
              '<span class="pn-dymo" style="writing-mode:vertical-rl;transform:rotate(184deg);">CHANNEL</span>' +
            '</div>' +
            '<div style="display:flex;align-items:center;gap:4px;margin-top:8px;">' +
              '<button type="button" class="pn-btn c-yellow on" data-law="-6"><span class="pn-cap" style="font-size:16px;">-6</span></button>' +
              '<button type="button" class="pn-btn c-yellow" data-law="-3"><span class="pn-cap" style="font-size:16px;">-3</span></button>' +
              '<button type="button" class="pn-btn c-yellow" data-law="0"><span class="pn-cap" style="font-size:16px;">0</span></button>' +
              '<span class="pn-dymo" style="writing-mode:vertical-rl;transform:rotate(183.5deg);">PAN LAW</span>' +
            '</div>' +
          '</div>' +
        '</div>' +
        '<div style="display:flex;align-items:flex-end;justify-content:space-between;margin-top:7px;padding:0 3px;">' +
          '<span style="font-family:\'Black Ops One\',Impact,serif;font-size:19px;color:#ccc6b0;letter-spacing:0.04em;">PANIPULATOR</span>' +
          '<div style="text-align:right;line-height:1;color:#bdb9a6;"><div style="font-family:\'Roboto Slab\',Georgia,serif;font-size:14.5px;font-weight:700;">boz<sup style="font-size:6px;">TM</sup></div><div style="font-size:5.8px;letter-spacing:0.22em;font-weight:600;margin-top:1px;">DIGITAL LABS</div></div>' +
        '</div>' +
      '</div>' +
      '<div style="height:11px;background:linear-gradient(180deg,#0b0d09,#141712 45%,#090a08);border-top:1px solid #070806;display:flex;justify-content:flex-end;align-items:flex-end;padding:0 3px 2px;"><svg width="8" height="8" viewBox="0 0 9 9" opacity="0.55"><path d="M8 1L1 8M8 4.5L4.5 8M8 7.5L7.5 8" stroke="#9ea296" stroke-width="1"/></svg></div>';
    document.body.appendChild(ePN);
    makeDraggable(ePN, document.getElementById('pn-hdr'));
    bindCloseBtn(ePN, function(){ closePluginWindow('panipulator', false); });
    document.getElementById('pn-pwr').onclick = function(){ liveCfg.panipulator.on = !liveCfg.panipulator.on; if(!liveCfg.panipulator.on && typeof P === 'object' && P){ P._pnpJson = ''; } commitLive(false, true); };
    document.getElementById('pn-pl').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.polL = !liveCfg.panipulator.polL; commitLive(); };
    document.getElementById('pn-pr').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.polR = !liveCfg.panipulator.polR; commitLive(); };
    document.getElementById('pn-swap').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.swap = !liveCfg.panipulator.swap; commitLive(); };
    document.getElementById('pn-mono').onclick = function(){ liveCfg.panipulator.on = true; var m = !(liveCfg.panipulator.mode === 'mono' || liveCfg.panipulator.mono); liveCfg.panipulator.mono = m; liveCfg.panipulator.mode = m ? 'mono' : 'stereo'; commitLive(); };
    document.getElementById('pn-cL').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'left' ? 'stereo' : 'left'; liveCfg.panipulator.mono = false; commitLive(); };
    document.getElementById('pn-cS').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'diff' ? 'stereo' : 'diff'; liveCfg.panipulator.mono = false; commitLive(); };
    document.getElementById('pn-cR').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'right' ? 'stereo' : 'right'; liveCfg.panipulator.mono = false; commitLive(); };
    document.getElementById('pn-oL').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'left' ? 'stereo' : 'left'; liveCfg.panipulator.mono = false; commitLive(); };
    document.getElementById('pn-oS').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'mono' ? 'stereo' : 'mono'; liveCfg.panipulator.mono = liveCfg.panipulator.mode === 'mono'; commitLive(); };
    document.getElementById('pn-oR').onclick = function(){ liveCfg.panipulator.on = true; liveCfg.panipulator.mode = liveCfg.panipulator.mode === 'right' ? 'stereo' : 'right'; liveCfg.panipulator.mono = false; commitLive(); };
    document.getElementById('pn-lofi').onclick = function(){ pnLocal.lofi = !pnLocal.lofi; if(window.PaniNodes && window.PaniNodes.lofiFilter) window.PaniNodes.lofiFilter.frequency.value = pnLocal.lofi ? 2800 : 20000; renderPanipulatorUI(); };
    document.getElementById('pn-link').onclick = function(){ pnLocal.link = !pnLocal.link; renderPanipulatorUI(); };
    ePN.querySelectorAll('[data-law]').forEach(function(b){ b.onclick = function(){ pnLocal.law = Number(b.getAttribute('data-law')); renderPanipulatorUI(); }; });
    function renderPanipulatorUI(){
      var pn = liveCfg.panipulator || {};
      var md = pn.mode || (pn.mono ? 'mono' : 'stereo');
      document.getElementById('pn-pl').classList.toggle('on', !!pn.polL);
      document.getElementById('pn-pr').classList.toggle('on', !!pn.polR);
      document.getElementById('pn-swap').classList.toggle('on', !!pn.swap);
      document.getElementById('pn-mono').classList.toggle('on', md === 'mono');
      document.getElementById('pn-cL').classList.toggle('on', md === 'stereo' || md === 'left');
      document.getElementById('pn-cS').classList.toggle('on', md === 'diff');
      document.getElementById('pn-cR').classList.toggle('on', md === 'stereo' || md === 'right');
      document.getElementById('pn-oL').classList.toggle('on', md === 'stereo' || md === 'left');
      document.getElementById('pn-oS').classList.toggle('on', md === 'mono');
      document.getElementById('pn-oR').classList.toggle('on', md === 'stereo' || md === 'right');
      document.getElementById('pn-lofi').classList.toggle('on', pnLocal.lofi);
      document.getElementById('pn-link').classList.toggle('on', pnLocal.link);
      ePN.querySelectorAll('[data-law]').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-law')) === pnLocal.law); });
      document.getElementById('pn-preset').textContent = md === 'mono' ? 'Audience Perspective is just Mono' : (pnLocal.lofi ? 'Small Speaker Lo-Fi Check' : (pn.swap ? 'Swapped Stereo Field' : 'Stereo Reference Pass'));
      document.getElementById('pn-pwr').style.background = pn.on ? '#eae1be' : '#3a3a34';
    }

    // =========================================================================
    // 5. IEM STEREOENCODER (#vst-stereoenc) — EXACT DARK JUCE UI + POLAR SPHERE
    // =========================================================================
    var eSE = document.createElement('div'); eSE.id = 'vst-stereoenc'; eSE.className = 'lvst';
    var seOrder = 5;
    function mkIemKnob(id, lbl, col){
      return '<div style="display:flex;flex-direction:column;align-items:center;">' +
        '<div id="'+id+'" data-nodrag="1" style="width:52px;height:52px;cursor:ns-resize;touch-action:none;">' +
          '<svg width="52" height="52" viewBox="0 0 58 58" style="display:block;">' +
            '<circle cx="29" cy="29" r="25.1" fill="#1f1f1f"/>' +
            '<circle cx="29" cy="29" r="23.6" fill="none" stroke="#181818" stroke-width="2.4"/>' +
            '<path class="ie-arc" d="" fill="none" stroke="'+col+'" stroke-width="2.4" stroke-linecap="round"/>' +
            '<circle cx="29" cy="29" r="18.8" fill="none" stroke="#1a1a1a" stroke-width="2.4"/>' +
            '<circle cx="29" cy="29" r="16.6" fill="#d4d4d4" stroke="'+col+'" stroke-width="2.5"/>' +
            '<g class="ie-ptr" transform="rotate(0 29 29)"><line x1="29" y1="27.5" x2="29" y2="13.8" stroke="#3b3b3b" stroke-width="2" stroke-linecap="round"/></g>' +
          '</svg>' +
        '</div>' +
        '<div id="'+id+'-v" style="margin-top:2px;padding:1.5px 6px;border-radius:999px;background:#070707;color:#fff;font-size:9.5px;font-weight:600;font-variant-numeric:tabular-nums;min-width:50px;text-align:center;">0.00 °</div>' +
        '<span style="margin-top:3px;font-size:10px;color:#e8e8e8;">'+lbl+'</span>' +
      '</div>';
    }
    var ieLogoBitmap = ['..1.............','................','.11..111..11.11.','..1.1...1.1.1.1.','..1.11111.1.1.1.','..1.1.....1.1.1.','.111.111..1.1.1.'];
    var ieLogoRects = '';
    ieLogoBitmap.forEach(function(row, r){ for(var c=0;c<row.length;c++){ if(row[c]==='1') ieLogoRects += '<rect x="'+(c*2.5+1.2).toFixed(1)+'" y="'+(r*2.5+1.2).toFixed(1)+'" width="1.75" height="1.75" rx="0.35" fill="#9a9a9a"/>'; } });
    var ieWaveBars = [2.5,5,10,15,7,13,8,5,2.5].map(function(h, idx){ var x = 2 + idx*3.2; return '<line x1="'+x.toFixed(1)+'" y1="'+(9-h/2).toFixed(1)+'" x2="'+x.toFixed(1)+'" y2="'+(9+h/2).toFixed(1)+'" stroke="#9c9c9c" stroke-width="1.5" stroke-linecap="round"/>'; }).join('');
    eSE.innerHTML =
      '<button type="button" class="lvst-x" id="se-cls">×</button>' +
      '<div class="ie-hdr" id="se-hdr">' +
        '<div style="display:flex;align-items:center;gap:6px;color:#9a9a9a;"><svg width="28" height="16" viewBox="0 0 30 18">'+ieWaveBars+'</svg><span style="font-size:12px;font-weight:600;">2</span></div>' +
        '<div style="font-size:19px;letter-spacing:-0.02em;line-height:1;"><span style="font-weight:700;">Stereo</span><span style="font-weight:200;color:#ebebeb;">Encoder</span></div>' +
        '<div style="display:flex;align-items:center;gap:6px;">' +
          '<svg width="24" height="24" viewBox="0 0 32 32"><defs><clipPath id="ie-mc"><circle cx="16" cy="16" r="14"/></clipPath></defs><circle cx="16" cy="16" r="14" fill="#9a9a9a"/><g clip-path="url(#ie-mc)"><circle cx="16" cy="6" r="10.5" fill="#2d2d2d"/><circle cx="16" cy="26" r="10.5" fill="#2d2d2d"/><circle cx="6" cy="16" r="10.5" fill="#2d2d2d"/><circle cx="26" cy="16" r="10.5" fill="#2d2d2d"/><circle cx="16" cy="11.5" r="4.5" fill="#d0d0d0" opacity="0.88"/><circle cx="16" cy="20.5" r="4.5" fill="#d0d0d0" opacity="0.88"/><circle cx="11.5" cy="16" r="4.5" fill="#d0d0d0" opacity="0.88"/><circle cx="20.5" cy="16" r="4.5" fill="#d0d0d0" opacity="0.88"/><circle cx="16" cy="16" r="2.2" fill="#2d2d2d"/></g></svg>' +
          '<div style="display:flex;flex-direction:column;gap:2px;">' +
            '<button type="button" id="se-sn3d" style="display:flex;align-items:center;gap:4px;background:none;border:none;padding:0;cursor:pointer;"><span style="padding:1px 9px;border-radius:999px;background:#070707;color:#fff;font-size:9.5px;font-weight:600;min-width:46px;text-align:center;">SN3D</span><svg width="8" height="5" viewBox="0 0 10 6" fill="none" stroke="#e5e5e5" stroke-width="1.7"><path d="M1 1l4 4 4-4"/></svg></button>' +
            '<button type="button" id="se-ord" style="display:flex;align-items:center;gap:4px;background:none;border:none;padding:0;cursor:pointer;"><span style="padding:1px 9px;border-radius:999px;background:#070707;color:#fff;font-size:9.5px;font-weight:600;min-width:46px;text-align:center;">5th</span><svg width="8" height="5" viewBox="0 0 10 6" fill="none" stroke="#e5e5e5" stroke-width="1.7"><path d="M1 1l4 4 4-4"/></svg></button>' +
          '</div>' +
        '</div>' +
      '</div>' +
      '<div style="margin:0 12px;height:1px;background:#787878;"></div>' +
      '<div class="ie-body">' +
        '<svg id="se-sphere" data-nodrag="1" viewBox="0 0 256 256" style="width:100%;max-width:228px;height:auto;display:block;margin:0 auto;cursor:crosshair;touch-action:none;">' +
          '<defs><radialGradient id="ie-sp-bg" cx="50%" cy="50%" r="55%"><stop offset="0%" stop-color="#3c607f"/><stop offset="100%" stop-color="#2c4964"/></radialGradient></defs>' +
          '<text x="128" y="16" text-anchor="middle" font-size="10" font-weight="700" fill="#f0f0f0">FRONT</text>' +
          '<text x="128" y="250" text-anchor="middle" font-size="10" font-weight="700" fill="#f0f0f0">BACK</text>' +
          '<text x="11" y="110" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">L</text><text x="11" y="123" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">E</text><text x="11" y="136" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">F</text><text x="11" y="149" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">T</text>' +
          '<text x="245" y="103" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">R</text><text x="245" y="116" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">I</text><text x="245" y="129" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">G</text><text x="245" y="142" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">H</text><text x="245" y="155" text-anchor="middle" font-size="9.5" font-weight="700" fill="#f0f0f0">T</text>' +
          '<circle cx="128" cy="128" r="104" fill="url(#ie-sp-bg)" stroke="#dde6ee" stroke-width="1.25"/>' +
          '<circle cx="128" cy="128" r="25" fill="none" stroke="rgba(175,205,230,0.24)" stroke-width="0.9"/><circle cx="128" cy="128" r="50" fill="none" stroke="rgba(175,205,230,0.24)" stroke-width="0.9"/><circle cx="128" cy="128" r="76" fill="none" stroke="rgba(175,205,230,0.24)" stroke-width="0.9"/><circle cx="128" cy="128" r="98" fill="none" stroke="rgba(175,205,230,0.24)" stroke-width="0.9"/>' +
          '<line x1="24" y1="128" x2="232" y2="128" stroke="rgba(18,30,42,0.46)" stroke-width="0.9"/><line x1="128" y1="24" x2="128" y2="232" stroke="rgba(18,30,42,0.46)" stroke-width="0.9"/><line x1="54" y1="54" x2="202" y2="202" stroke="rgba(18,30,42,0.46)" stroke-width="0.9"/><line x1="202" y1="54" x2="54" y2="202" stroke="rgba(18,30,42,0.46)" stroke-width="0.9"/>' +
          '<g id="se-pt-L"><circle cx="100" cy="70" r="10.5" fill="#00f2ff"/><text x="100" y="74" text-anchor="middle" font-size="12" font-weight="700" fill="#0e1418">L</text></g>' +
          '<g id="se-pt-C"><circle cx="128" cy="60" r="10.5" fill="#ffffff"/><text x="128" y="64" text-anchor="middle" font-size="12" font-weight="700" fill="#0e1418">C</text></g>' +
          '<g id="se-pt-R"><circle cx="156" cy="70" r="10.5" fill="#ff0c0c"/><text x="156" y="74" text-anchor="middle" font-size="12" font-weight="700" fill="#0e1418">R</text></g>' +
        '</svg>' +
        '<div style="display:flex;flex-direction:column;gap:10px;">' +
          '<div><div style="font-size:12.5px;font-weight:600;padding-bottom:3px;border-bottom:1px solid #7a7a7a;margin-bottom:7px;">Azimuth, Elevation, Roll, Width</div><div style="display:grid;grid-template-columns:repeat(4,1fr);gap:2px;">' +
            mkIemKnob('se-k-az','Azimuth','#00c8ff') + mkIemKnob('se-k-el','Elevation','#62e800') + mkIemKnob('se-k-rl','Roll','#ff9c00') + mkIemKnob('se-k-wd','Width','#e6192e') +
          '</div></div>' +
          '<div><div style="font-size:12.5px;font-weight:600;padding-bottom:3px;border-bottom:1px solid #7a7a7a;margin-bottom:6px;">Quaternions</div>' +
            ['W','X','Y','Z'].map(function(k){
              return '<div style="display:grid;grid-template-columns:14px 48px 1fr;align-items:center;gap:6px;margin-bottom:5px;">' +
                '<span style="font-size:10.5px;color:#e0e0e0;">'+k+'</span>' +
                '<span id="se-qv-'+k+'" style="padding:1.5px 5px;border-radius:999px;background:#070707;font-size:10px;font-weight:600;text-align:center;font-variant-numeric:tabular-nums;">0.00</span>' +
                '<div style="position:relative;height:7px;border-radius:999px;background:#1e1e1e;"><div id="se-qb-'+k+'" style="position:absolute;top:0;bottom:0;border-radius:999px;background:#255d73;left:50%;width:0%;"></div><span id="se-qt-'+k+'" style="position:absolute;top:-3px;width:13px;height:13px;border-radius:50%;transform:translateX(-50%);left:50%;background:#d4d4d4;border:2px solid #26c6ff;"></span></div>' +
              '</div>';
            }).join('') +
          '</div>' +
        '</div>' +
      '</div>' +
      '<div style="display:flex;align-items:flex-end;justify-content:space-between;padding:4px 12px 8px;"><svg width="42" height="19" viewBox="0 0 42 19" opacity="0.85">'+ieLogoRects+'</svg><span style="font-size:10px;color:#969696;">v0.9.4</span></div>';
    document.body.appendChild(eSE);
    makeDraggable(eSE, document.getElementById('se-hdr'));
    bindCloseBtn(eSE, function(){ closePluginWindow('stereoEnc', false); });
    document.getElementById('se-sn3d').onclick = function(){ liveCfg.stereoEnc.on = true; liveCfg.stereoEnc.sn3d = (liveCfg.stereoEnc.sn3d === false); commitLive(); };
    document.getElementById('se-ord').onclick = function(){ seOrder = seOrder >= 7 ? 1 : seOrder + 1; renderStereoEncUI(); };
    bindKnobDrag(document.getElementById('se-k-az'), { min:-180, max:180, def:0, step:0.5, get:function(){return liveCfg.stereoEnc.az||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.az=v;} });
    bindKnobDrag(document.getElementById('se-k-el'), { min:-90, max:90, def:0, step:0.5, get:function(){return liveCfg.stereoEnc.el||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.el=v;} });
    bindKnobDrag(document.getElementById('se-k-rl'), { min:-180, max:180, def:0, step:0.5, get:function(){return liveCfg.stereoEnc.roll||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.roll=v;} });
    bindKnobDrag(document.getElementById('se-k-wd'), { min:-360, max:360, def:51.6, step:0.5, get:function(){return liveCfg.stereoEnc.width||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.width=v;} });
    (function(){
      var sp = document.getElementById('se-sphere'), dr = false;
      function upd(e){
        var r = sp.getBoundingClientRect();
        var nx = ((e.clientX - r.left)/r.width - 0.5)*2, ny = ((e.clientY - r.top)/r.height - 0.5)*2;
        var dist = Math.min(1, Math.hypot(nx, ny));
        liveCfg.stereoEnc.on = true;
        liveCfg.stereoEnc.az = Math.round((-Math.atan2(nx, -ny) * 180 / Math.PI) * 100) / 100;
        liveCfg.stereoEnc.el = Math.round((1 - dist) * 90 * 100) / 100;
        commitLive();
      }
      sp.addEventListener('pointerdown', function(e){ e.preventDefault(); dr = true; try{sp.setPointerCapture(e.pointerId);}catch(_){} upd(e); });
      sp.addEventListener('pointermove', function(e){ if(dr) upd(e); });
      sp.addEventListener('pointerup', function(){ dr = false; });
      sp.addEventListener('pointercancel', function(){ dr = false; });
    })();
    function setIemKnob(id, val, min, max){
      var el = document.getElementById(id); if(!el) return;
      var cl = Math.max(min, Math.min(max, val));
      var deg = -135 + ((cl - min) / (max - min)) * 270;
      var ptr = el.querySelector('.ie-ptr'); if(ptr) ptr.setAttribute('transform', 'rotate('+deg.toFixed(1)+' 29 29)');
      var a0 = Math.min(0, deg), a1 = Math.max(0, deg);
      var arc = el.querySelector('.ie-arc');
      if(arc){
        if(Math.abs(a1 - a0) > 1.2){
          var p0x = 29 + Math.cos((a0-90)*Math.PI/180)*23.6, p0y = 29 + Math.sin((a0-90)*Math.PI/180)*23.6;
          var p1x = 29 + Math.cos((a1-90)*Math.PI/180)*23.6, p1y = 29 + Math.sin((a1-90)*Math.PI/180)*23.6;
          arc.setAttribute('d', 'M '+p0x.toFixed(1)+' '+p0y.toFixed(1)+' A 23.6 23.6 0 '+((a1-a0)>180?1:0)+' 1 '+p1x.toFixed(1)+' '+p1y.toFixed(1));
        } else { arc.setAttribute('d', ''); }
      }
      var ve = document.getElementById(id+'-v'); if(ve) ve.textContent = cl.toFixed(2) + ' °';
    }
    function renderStereoEncUI(){
      var se = liveCfg.stereoEnc || {};
      var az = Number(se.az)||0, el = Number(se.el)||0, rl = Number(se.roll)||0, wd = Number(se.width)||0;
      setIemKnob('se-k-az', az, -180, 180); setIemKnob('se-k-el', el, -90, 90);
      setIemKnob('se-k-rl', rl, -180, 180); setIemKnob('se-k-wd', wd, -360, 360);
      var snSpan = document.querySelector('#se-sn3d span'); if(snSpan) snSpan.textContent = se.sn3d === false ? 'N3D' : 'SN3D';
      var oSpan = document.querySelector('#se-ord span'); if(oSpan) oSpan.textContent = seOrder===1?'1st':(seOrder===2?'2nd':(seOrder===3?'3rd':(seOrder+'th')));
      var proj = function(aD, eD){ var rr = Math.max(0.05, Math.min(0.96, 1 - Math.abs(eD)/90))*104, rd = (-aD*Math.PI)/180; return { x: 128+Math.sin(rd)*rr, y: 128-Math.cos(rd)*rr }; };
      var hw = wd * 0.5, rRad = rl * Math.PI / 180;
      var pC = proj(az, el), pL = proj(az + hw*Math.cos(rRad), Math.max(-85, Math.min(85, el - hw*0.35*Math.sin(rRad)))), pR = proj(az - hw*Math.cos(rRad), Math.max(-85, Math.min(85, el + hw*0.35*Math.sin(rRad))));
      [['se-pt-L',pL],['se-pt-C',pC],['se-pt-R',pR]].forEach(function(pair){
        var g = document.getElementById(pair[0]); if(!g) return;
        g.querySelector('circle').setAttribute('cx', pair[1].x.toFixed(1)); g.querySelector('circle').setAttribute('cy', pair[1].y.toFixed(1));
        g.querySelector('text').setAttribute('x', pair[1].x.toFixed(1)); g.querySelector('text').setAttribute('y', (pair[1].y+4).toFixed(1));
      });
      // Exact Euler -> Quaternion W/X/Y/Z
      var cy = Math.cos((az*Math.PI/180)*0.5), sy = Math.sin((az*Math.PI/180)*0.5);
      var cp = Math.cos((el*Math.PI/180)*0.5), sp = Math.sin((el*Math.PI/180)*0.5);
      var cr = Math.cos((rl*Math.PI/180)*0.5), sr = Math.sin((rl*Math.PI/180)*0.5);
      var qs = { W: cr*cp*cy + sr*sp*sy, X: sr*cp*cy - cr*sp*sy, Y: cr*sp*cy + sr*cp*sy, Z: cr*cp*sy - sr*sp*cy };
      ['W','X','Y','Z'].forEach(function(k){
        var v = qs[k], pct = ((v + 1) / 2) * 100;
        var qv = document.getElementById('se-qv-'+k), qb = document.getElementById('se-qb-'+k), qt = document.getElementById('se-qt-'+k);
        if(qv) qv.textContent = v.toFixed(2);
        if(qb){ qb.style.left = Math.min(50, pct).toFixed(1)+'%'; qb.style.width = Math.abs(pct - 50).toFixed(1)+'%'; }
        if(qt) qt.style.left = pct.toFixed(1)+'%';
      });
    }

    // =========================================================================
    // 6. VENN AUDIO QUICK HAAS (#vst-quickhaas) — EXACT 1:1 SQUARE HARDWARE
    // =========================================================================
    var eQH = document.createElement('div'); eQH.id = 'vst-quickhaas'; eQH.className = 'lvst';
    eQH.innerHTML =
      '<div class="qh-hdr" id="qh-hdr">' +
        '<svg width="26" height="25" viewBox="0 0 28 26"><circle cx="10.2" cy="9.2" r="7.4" fill="#d9cf44" opacity="0.86"/><circle cx="17.8" cy="10.4" r="7.4" fill="#8ecbef" opacity="0.84"/><circle cx="13.4" cy="16.8" r="7.4" fill="#9cdbc2" opacity="0.84"/></svg>' +
        '<span style="font-size:16px;font-weight:600;letter-spacing:-0.01em;">Quick Haas</span>' +
      '</div>' +
      '<button type="button" class="lvst-x" id="vqh-cls" title="Cerrar">×</button>' +
      '<div style="height:220px;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:8px 16px 12px;position:relative;">' +
        '<div id="qh-dial" data-nodrag="1" style="width:88px;height:88px;cursor:ns-resize;touch-action:none;">' +
          '<svg width="88" height="88" viewBox="0 0 100 100" style="display:block;">' +
            '<circle cx="50" cy="50" r="46" fill="#174375" stroke="#787878" stroke-width="4"/>' +
            '<g id="qh-ptr" transform="rotate(0 50 50)"><rect x="45" y="4.2" width="10" height="33" rx="0.8" fill="#ffffff"/></g>' +
          '</svg>' +
        '</div>' +
        '<div id="qh-val" style="margin-top:9px;font-size:13px;font-weight:500;color:#111;font-variant-numeric:tabular-nums;">00.0ms C</div>' +
        '<div style="margin-top:12px;font-size:14px;color:#141414;">Stereo Input Routing</div>' +
        '<div style="margin-top:9px;display:grid;grid-template-columns:repeat(4,1fr);gap:6px;width:100%;">' +
          [{st:0,l:'L + R'},{st:1,l:'Dual L'},{st:2,l:'Dual R'},{st:3,l:'Mono'}].map(function(r){
            return '<div style="display:flex;flex-direction:column;align-items:center;gap:4px;"><button type="button" class="qh-rb" data-st="'+r.st+'"></button><span style="font-size:11px;color:#141414;white-space:nowrap;">'+r.l+'</span></div>';
          }).join('') +
        '</div>' +
        '<span style="position:absolute;bottom:4px;right:4px;width:16px;height:16px;border-radius:3px;background:linear-gradient(180deg,#e4e4e4,#cacaca);border:1px solid #828282;font-size:10px;font-weight:600;color:#222;display:flex;align-items:center;justify-content:center;">?</span>' +
      '</div>';
    document.body.appendChild(eQH);
    makeDraggable(eQH, document.getElementById('qh-hdr'));
    bindCloseBtn(eQH, function(){ closePluginWindow('quickHaas', false); });
    bindKnobDrag(document.getElementById('qh-dial'), { min:-20, max:20, def:0, step:0.1, sens:165, get:function(){return Number(liveCfg.quickHaas.ms)||0;}, set:function(v){liveCfg.quickHaas.on=true;liveCfg.quickHaas.ms=Number(v.toFixed(1));} });
    eQH.querySelectorAll('.qh-rb').forEach(function(b){ b.onclick = function(){ liveCfg.quickHaas.on = true; liveCfg.quickHaas.stereoType = Number(b.getAttribute('data-st')); commitLive(); }; });
    function renderQuickHaasUI(){
      var qh = liveCfg.quickHaas || {}, ms = Number(qh.ms)||0;
      var deg = (ms / 20) * 135;
      document.getElementById('qh-ptr').setAttribute('transform', 'rotate('+deg.toFixed(1)+' 50 50)');
      var absStr = Math.abs(ms).toFixed(1); if(absStr.length < 4) absStr = '0' + absStr;
      document.getElementById('qh-val').textContent = absStr + 'ms ' + (ms > 0.05 ? 'R' : (ms < -0.05 ? 'L' : 'C'));
      var st = Number(qh.stereoType)||0;
      eQH.querySelectorAll('.qh-rb').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-st')) === st); });
    }

    // =========================================================================
    // 7. SLEEPY-TIME RECORDS PØLARITY (#vst-polarity) — ROYAL BLUE + NEON LED
    // =========================================================================
    var ePL = document.createElement('div'); ePL.id = 'vst-polarity'; ePL.className = 'lvst';
    ePL.innerHTML =
      '<button type="button" class="lvst-x" id="pl-cls">×</button>' +
      '<div id="pl-hdr" style="text-align:center;cursor:move;">' +
        '<div style="font-size:33px;font-weight:800;letter-spacing:0.03em;line-height:1;color:#eef3f8;-webkit-text-stroke:1px #06213f;paint-order:stroke fill;text-shadow:0 2px 2px rgba(0,0,0,0.62);">PØLARITY</div>' +
        '<div style="font-size:14px;font-weight:700;font-style:italic;margin-top:2px;color:#e6eef5;-webkit-text-stroke:0.65px #06213f;paint-order:stroke fill;text-shadow:0 1.5px 2px rgba(0,0,0,0.62);">Sleepy-Time Records</div>' +
        '<div style="height:1.5px;margin:8px 10px 0;background:linear-gradient(90deg,rgba(255,255,255,0.08),rgba(255,255,255,0.95),rgba(255,255,255,0.08));"></div>' +
      '</div>' +
      '<div style="display:grid;grid-template-columns:repeat(4,1fr);gap:10px;margin-top:22px;padding:0 4px;">' +
        [{k:'off',l:'OFF'},{k:'l',l:'L'},{k:'r',l:'R'},{k:'lr',l:'L+R'}].map(function(b){
          return '<button type="button" data-pm="'+b.k+'" style="display:flex;flex-direction:column;align-items:center;gap:8px;background:none;border:none;padding:0;cursor:pointer;">' +
            '<span style="font-size:14px;font-weight:800;color:#eff4f8;-webkit-text-stroke:0.7px #06213f;paint-order:stroke fill;text-shadow:0 1.5px 2px rgba(0,0,0,0.68);">'+b.l+'</span>' +
            '<span class="pl-led"></span>' +
            '<span class="pl-key"></span>' +
          '</button>';
        }).join('') +
      '</div>';
    document.body.appendChild(ePL);
    makeDraggable(ePL, document.getElementById('pl-hdr'));
    bindCloseBtn(ePL, function(){ closePluginWindow('polarity', false); });
    ePL.querySelectorAll('[data-pm]').forEach(function(b){
      b.onclick = function(){
        var m = b.getAttribute('data-pm');
        liveCfg.polarity.on = (m !== 'off');
        liveCfg.polarity.mode = m;
        if(m === 'off' && typeof P === 'object' && P){ P._polMode = 'off'; }
        commitLive(false, true);
      };
    });
    function renderPolarityUI(){
      var pl = liveCfg.polarity || {}, m = pl.on ? String(pl.mode || 'off').toLowerCase() : 'off';
      ePL.querySelectorAll('[data-pm]').forEach(function(b){
        var act = b.getAttribute('data-pm') === m;
        b.querySelector('.pl-led').classList.toggle('on', act);
        b.querySelector('.pl-key').classList.toggle('on', act);
      });
    }

    // =========================================================================
    // 8. GFM PSYPAN (#vst-psypan) — 12-LOBE SCALLOPED WHITE GEARS + CYAN CAP
    // =========================================================================
    var ePP = document.createElement('div'); ePP.id = 'vst-psypan'; ePP.className = 'lvst';
    function mkPsypanGear(id, lbl, large, tickMode){
      var sz = large ? 96 : 68, cx = sz/2, rOut = large ? 41 : 28.5, rG = large ? 28 : 19.5, rC = large ? 20.5 : 14.2;
      var gd = [];
      for(var i = 0; i < 12; i++){
        var a0 = (i*2*Math.PI)/12, a1 = ((i+0.5)*2*Math.PI)/12, a2 = ((i+1)*2*Math.PI)/12, rV = rG - (large?3.8:2.7);
        if(i === 0) gd.push('M '+(cx+Math.cos(a0)*rG).toFixed(1)+' '+(cx+Math.sin(a0)*rG).toFixed(1));
        gd.push('Q '+(cx+Math.cos(a1)*rV).toFixed(1)+' '+(cx+Math.sin(a1)*rV).toFixed(1)+' '+(cx+Math.cos(a2)*rG).toFixed(1)+' '+(cx+Math.sin(a2)*rG).toFixed(1));
      }
      gd.push('Z');
      var pol = function(d, rr){ var rd = (d-90)*Math.PI/180; return { x: cx+Math.cos(rd)*rr, y: cx+Math.sin(rd)*rr }; };
      var arc = function(a0, a1, rr){ var p0 = pol(a0,rr), p1 = pol(a1,rr); return 'M '+p0.x.toFixed(1)+' '+p0.y.toFixed(1)+' A '+rr+' '+rr+' 0 '+((a1-a0)>180?1:0)+' 1 '+p1.x.toFixed(1)+' '+p1.y.toFixed(1); };
      var scaleSvg = '';
      if(tickMode){
        scaleSvg += '<path d="'+arc(-135,135,rOut)+'" fill="none" stroke="#767676" stroke-width="1.6"/>';
        for(var t=0;t<9;t++){ var d = -135+t*33.75, p1 = pol(d,rOut-8), p2 = pol(d,rOut); scaleSvg += '<line x1="'+p1.x.toFixed(1)+'" y1="'+p1.y.toFixed(1)+'" x2="'+p2.x.toFixed(1)+'" y2="'+p2.y.toFixed(1)+'" stroke="#969696" stroke-width="1.3"/>'; }
      } else {
        scaleSvg += '<path d="'+arc(-135,135,rOut-1.5)+'" fill="none" stroke="#646464" stroke-width="1.4"/><path class="pp-arc" d="" fill="none" stroke="#ffffff" stroke-width="5.5"/>';
      }
      var triPts = rC+',1.2 '+(rC-(large?4.2:3.1))+','+(rC*0.78).toFixed(1)+' '+(rC+(large?4.2:3.1))+','+(rC*0.78).toFixed(1);
      return '<div style="display:flex;flex-direction:column;align-items:center;">' +
        '<div id="'+id+'" data-nodrag="1" style="width:'+sz+'px;height:'+sz+'px;position:relative;cursor:ns-resize;touch-action:none;">' +
          '<svg width="'+sz+'" height="'+sz+'" viewBox="0 0 '+sz+' '+sz+'" style="display:block;">' + scaleSvg + '<g class="pp-gear" transform="rotate(0 '+cx+' '+cx+')"><path d="'+gd.join(' ')+'" fill="#ffffff" stroke="#9da6ac" stroke-width="0.8"/></g></svg>' +
          '<div class="pp-cap" style="pointer-events:none;position:absolute;left:'+(cx-rC).toFixed(1)+'px;top:'+(cx-rC).toFixed(1)+'px;width:'+(rC*2).toFixed(1)+'px;height:'+(rC*2).toFixed(1)+'px;border-radius:50%;background:conic-gradient(from 15deg,#001012 0 40deg,#00e8ec 80deg,#4dffff 105deg,#00b8c0 135deg,#000a0c 175deg 215deg,#00e8ec 260deg,#4dffff 285deg,#00b8c0 315deg,#001012 360deg);border:1.5px solid #04191c;box-shadow:inset 0 0 4px rgba(0,0,0,0.75);display:flex;align-items:center;justify-content:center;">' +
            '<svg width="'+(rC*2).toFixed(1)+'" height="'+(rC*2).toFixed(1)+'" viewBox="0 0 '+(rC*2).toFixed(1)+' '+(rC*2).toFixed(1)+'"><polygon points="'+triPts+'" fill="#ffffff"/></svg>' +
          '</div>' +
        '</div>' +
        '<span style="margin-top:3px;font-size:13px;font-weight:700;font-variant:small-caps;letter-spacing:0.06em;color:#fff;text-shadow:-0.8px 0 0 rgba(0,220,255,0.65),0.8px 0 0 rgba(255,150,0,0.55);">'+lbl+'</span>' +
      '</div>';
    }
    ePP.innerHTML =
      '<button type="button" class="lvst-x" id="pp-cls">×</button>' +
      '<div style="pointer-events:none;position:absolute;left:0;right:0;top:36%;height:35%;background:#737373;"></div>' +
      '<div style="position:relative;z-index:2;height:100%;padding:7px 14px 10px;display:flex;flex-direction:column;justify-content:space-between;">' +
        '<div id="pp-hdr" style="display:flex;align-items:center;justify-content:center;gap:8px;cursor:move;">' +
          '<span style="height:11px;flex:1;background:linear-gradient(90deg,transparent 5%,#fff 100%);"></span>' +
          '<span style="font-family:\'Roboto Slab\',Georgia,serif;font-size:23px;font-weight:900;color:#fff;line-height:1;text-shadow:-1px 0 0.5px rgba(0,225,255,0.65),1px 0 0.5px rgba(255,145,0,0.55);">Psypan</span>' +
          '<span style="height:11px;flex:1;background:linear-gradient(90deg,#fff 0%,transparent 95%);"></span>' +
        '</div>' +
        '<div style="flex:1;margin:6px 0 4px;border-radius:18px;padding:8px 10px;background:#000;border:3px solid #5e666d;box-shadow:inset 0 0 0 2px #262b30,0 4px 12px rgba(0,0,0,0.65);display:flex;align-items:center;justify-content:space-between;">' +
          mkPsypanGear('pp-k-w','Width',false,false) +
          mkPsypanGear('pp-k-p','Pan',true,true) +
          mkPsypanGear('pp-k-i','ITD',false,false) +
        '</div>' +
      '</div>' +
      '<span style="position:absolute;bottom:5px;right:5px;z-index:3;width:20px;height:20px;border-radius:50%;background:linear-gradient(180deg,#fff,#9098a0 52%,#3a4046);border:1px solid #16181a;font-size:7px;font-weight:900;color:#111;display:flex;align-items:center;justify-content:center;">GFM</span>';
    document.body.appendChild(ePP);
    makeDraggable(ePP, document.getElementById('pp-hdr'));
    bindCloseBtn(ePP, function(){ closePluginWindow('psypan', false); });
    bindKnobDrag(document.getElementById('pp-k-w'), { min:0, max:1, def:0.74, step:0.01, get:function(){return liveCfg.psypan.width!==undefined?liveCfg.psypan.width:0.5;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.width=v;} });
    bindKnobDrag(document.getElementById('pp-k-p'), { min:0, max:1, def:0.5, step:0.01, get:function(){return liveCfg.psypan.pan!==undefined?liveCfg.psypan.pan:0.5;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.pan=v;} });
    bindKnobDrag(document.getElementById('pp-k-i'), { min:0, max:1, def:0.22, step:0.01, get:function(){return liveCfg.psypan.xitd!==undefined?liveCfg.psypan.xitd:0.5;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.xitd=v;} });
    function setPsypanKnob(id, val, large){
      var el = document.getElementById(id); if(!el) return;
      var n = Math.max(0, Math.min(1, val)), deg = -135 + n * 270, cx = large ? 48 : 34;
      el.querySelector('.pp-gear').setAttribute('transform', 'rotate('+deg.toFixed(1)+' '+cx+' '+cx+')');
      el.querySelector('.pp-cap').style.transform = 'rotate('+deg.toFixed(1)+'deg)';
      var arc = el.querySelector('.pp-arc');
      if(arc){
        if(n > 0.01){
          var rr = 24.7, a0 = -135, a1 = -135 + n * 270;
          var p0x = cx + Math.cos((a0-90)*Math.PI/180)*rr, p0y = cx + Math.sin((a0-90)*Math.PI/180)*rr;
          var p1x = cx + Math.cos((a1-90)*Math.PI/180)*rr, p1y = cx + Math.sin((a1-90)*Math.PI/180)*rr;
          arc.setAttribute('d', 'M '+p0x.toFixed(1)+' '+p0y.toFixed(1)+' A '+rr+' '+rr+' 0 '+((a1-a0)>180?1:0)+' 1 '+p1x.toFixed(1)+' '+p1y.toFixed(1));
        } else arc.setAttribute('d', '');
      }
    }
    function renderPsypanUI(){
      var ps = liveCfg.psypan || {};
      setPsypanKnob('pp-k-w', ps.width !== undefined ? ps.width : 0.5, false);
      setPsypanKnob('pp-k-p', ps.pan !== undefined ? ps.pan : 0.5, true);
      setPsypanKnob('pp-k-i', ps.xitd !== undefined ? ps.xitd : 0.5, false);
    }

    // =========================================================================
    // 9. BLUELAB BL-PRECEDENCE (#vst-precedence) — PURE BLACK + FLASK LOGO
    // =========================================================================
    var ePR = document.createElement('div'); ePR.id = 'vst-precedence'; ePR.className = 'lvst';
    ePR.innerHTML =
      '<button type="button" class="lvst-x" id="pr-cls">×</button>' +
      '<div id="pr-hdr" style="width:100%;height:100%;padding:12px 16px 10px;display:flex;flex-direction:column;align-items:center;justify-content:space-between;cursor:move;">' +
        '<div style="font-size:13.5px;font-weight:700;letter-spacing:0.04em;color:#666666;line-height:1;">DELAY</div>' +
        '<div id="pr-dial" data-nodrag="1" style="width:72px;height:72px;cursor:ns-resize;touch-action:none;">' +
          '<svg width="72" height="72" viewBox="0 0 80 80" style="display:block;">' +
            '<defs><radialGradient id="bl-kf" cx="50%" cy="46%" r="54%"><stop offset="0%" stop-color="#fff"/><stop offset="82%" stop-color="#f5f5fa"/><stop offset="100%" stop-color="#dedef0"/></radialGradient></defs>' +
            '<circle cx="40" cy="40" r="35" fill="url(#bl-kf)" stroke="#6269ff" stroke-width="6.5"/>' +
            '<g id="pr-ptr" transform="rotate(0 40 40)"><line x1="40" y1="40" x2="40" y2="7" stroke="#6269ff" stroke-width="5.6" stroke-linecap="round"/></g>' +
          '</svg>' +
        '</div>' +
        '<div style="text-align:center;">' +
          '<div style="display:flex;align-items:center;justify-content:center;gap:22px;"><span style="font-size:14.5px;font-weight:700;color:#666;">L</span><span id="pr-ms" style="font-size:13.5px;font-weight:700;color:#fff;font-variant-numeric:tabular-nums;min-width:64px;">0.00 ms</span><span style="font-size:14.5px;font-weight:700;color:#666;">R</span></div>' +
          '<div id="pr-smp" style="margin-top:3px;font-size:13px;font-weight:700;color:#fff;font-variant-numeric:tabular-nums;">0 smp</div>' +
        '</div>' +
        '<div style="width:100%;display:flex;align-items:flex-end;justify-content:space-between;">' +
          '<span style="font-family:\'Roboto Slab\',Georgia,serif;font-size:17.5px;font-weight:900;color:#091cff;letter-spacing:0.04em;transform:scaleX(1.32);transform-origin:left bottom;line-height:1;">PRECEDENCE</span>' +
          '<span style="font-size:10.5px;color:#646464;line-height:1;">v5.0.7</span>' +
          '<div style="display:flex;align-items:flex-end;gap:7px;">' +
            '<span style="width:15px;height:15px;border:1px solid #666;color:#909090;font-size:10px;font-weight:700;display:flex;align-items:center;justify-content:center;">?</span>' +
            '<svg width="26" height="34" viewBox="0 0 28 36" style="display:block;margin-bottom:-2px;"><circle cx="15.5" cy="3.5" r="1.4" fill="#1832ff"/><circle cx="12" cy="7" r="1.1" fill="#1832ff"/><path d="M10 10.5h8M11 10.5v7.5l-7 13a2 2 0 0 0 1.8 3h16.4a2 2 0 0 0 1.8-3l-7-13v-7.5" fill="rgba(18,36,230,0.28)" stroke="#1430ff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/><path d="M6.5 28h3.2l1.6-4.8 1.8 7.4 1.9-9.2 1.8 8.2 1.5-3.6h3.2" fill="none" stroke="#a8f028" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/></svg>' +
          '</div>' +
        '</div>' +
      '</div>';
    document.body.appendChild(ePR);
    makeDraggable(ePR, document.getElementById('pr-hdr'));
    bindCloseBtn(ePR, function(){ closePluginWindow('precedence', false); });
    bindKnobDrag(document.getElementById('pr-dial'), { min:-1, max:1, def:0, step:0.01, sens:180, get:function(){return Number(liveCfg.precedence.delay)||0;}, set:function(v){liveCfg.precedence.on=true;liveCfg.precedence.delay=Math.round(v*100)/100;} });
    function renderPrecedenceUI(){
      var d = Math.max(-1, Math.min(1, Number((liveCfg.precedence||{}).delay)||0));
      var deg = d * 135;
      document.getElementById('pr-ptr').setAttribute('transform', 'rotate('+deg.toFixed(1)+' 40 40)');
      var ms = Math.abs(d) * 5.0;
      document.getElementById('pr-ms').textContent = ms.toFixed(2) + ' ms';
      document.getElementById('pr-smp').textContent = Math.round(ms * 48) + ' smp';
    }

    // =========================================================================
    // Plugin Registry & Window Orchestration (ALL 9 EXACT PLUGINS)
    // =========================================================================
    var PLUGINS = [
      { key:'wider',       winId:'vst-wider',       name:'Polyverse Wider 2.0',    chkId:'chk_plg_wider' },
      { key:'effector',    winId:'vst-effector',    name:'Image-Line Effector',    chkId:'chk_plg_effector' },
      { key:'vumt',        winId:'vst-vumt',        name:'Klanghelm VUMT deluxe',  chkId:'chk_plg_vumt' },
      { key:'panipulator', winId:'vst-panipulator', name:'Boz Panipulator 3',      chkId:'chk_plg_panipulator' },
      { key:'stereoEnc',   winId:'vst-stereoenc',   name:'IEM StereoEncoder',      chkId:'chk_plg_stereoEnc' },
      { key:'quickHaas',   winId:'vst-quickhaas',   name:'Venn Audio QuickHaas',   chkId:'chk_plg_quickHaas' },
      { key:'polarity',    winId:'vst-polarity',    name:'Sleepy-Time PØLARITY',   chkId:'chk_plg_polarity' },
      { key:'psypan',      winId:'vst-psypan',      name:'GFM Psypan',             chkId:'chk_plg_psypan' },
      { key:'precedence',  winId:'vst-precedence',  name:'BlueLab BL-Precedence',  chkId:'chk_plg_precedence' }
    ];

    function isPluginActive(key){
      if(key === 'wider'){
        return Boolean(typeof P === 'object' && P && !P._widerBypass && ((Number(P.micWider) || 0) > 0 || P._widerMono));
      }
      if(key === 'effector'){
        return Boolean(liveCfg.effector && liveCfg.effector.on && !liveCfg.effector.bypass);
      }
      return Boolean(liveCfg[key] && liveCfg[key].on);
    }

    function setPluginActive(key, on){
      var enable = Boolean(on);
      if(key === 'wider'){
        if(typeof P === 'object' && P){
          P._widerBypass = !enable;
          if(!enable){
            P._widerMono = false;
          } else if(!(Number(P.micWider) > 0) && !P._widerMono){
            P.micWider = 100;
          }
        }
      } else if(liveCfg[key]){
        liveCfg[key].on = enable;
        if(key === 'effector'){
          liveCfg.effector.bypass = !enable;
        }
        if(!enable && typeof P === 'object' && P){
          if(key === 'quickHaas'){ P.micQuickHaas = 0; }
          else if(key === 'polarity'){ P._polMode = 'off'; }
          else if(key === 'panipulator'){ P._pnpJson = ''; }
        }
      }
      syncPluginTabSwitches();
      commitLive(true, true);
    }

    function openPluginWindow(key, autoEnable, opts){
      var pl = PLUGINS.find(function(x){ return x.key === key; });
      if(!pl) return;
      var w = document.getElementById(pl.winId);
      if(!w) return;
      if(autoEnable){
        setPluginActive(key, true);
      }
      w.style.display = 'block';
      w.classList.add('on');
      if(opts && typeof opts.top === 'number'){
        w.style.top = Math.round(opts.top) + 'px';
        w.style.left = '10px';
        w.style.right = 'auto';
        w.style.bottom = 'auto';
      }
      bringFront(w);
      syncAllPluginUIs();
      clampWinIntoView(w);
      try{
        requestAnimationFrame(function(){
          clampWinIntoView(w);
          if(window.__landerReportStealthRects) window.__landerReportStealthRects();
        });
      }catch(_){}
      setTimeout(function(){ clampWinIntoView(w); if(window.__landerReportStealthRects) window.__landerReportStealthRects(); }, 55);
      syncPluginTabSwitches();
      syncSpotBarUI();
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    }

    function closePluginWindow(key, alsoDisable){
      var pl = PLUGINS.find(function(x){ return x.key === key; });
      if(!pl) return;
      var w = document.getElementById(pl.winId);
      if(w){
        w.classList.remove('on');
        w.style.display = '';
      }
      if(alsoDisable){
        setPluginActive(key, false);
      } else {
        // v10.29: Closing a plugin window keeps its DSP effect active and its switch ON!
        syncPluginTabSwitches();
      }
      syncSpotBarUI();
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    }

    function syncPluginTabSwitches(){
      PLUGINS.forEach(function(pl){
        var chk = document.getElementById(pl.chkId);
        if(chk){ chk.checked = isPluginActive(pl.key); }
      });
    }

    function syncAllPluginUIs(){
      var fns = [
        renderWiderUI,
        renderEffectorUI,
        renderVumtUI,
        renderPanipulatorUI,
        renderStereoEncUI,
        renderQuickHaasUI,
        renderPolarityUI,
        renderPsypanUI,
        renderPrecedenceUI
      ];
      for(var fi = 0; fi < fns.length; fi++){
        try{ fns[fi](); }catch(_){}
      }
    }

    // =========================================================================
    // Real-Time Studio Spot Rack Launcher (#vst-spot-editor) — v10.32
    // Opens the EXACT real Studio VST windows from the Plugins tab (ZERO generic knobs!)
    // =========================================================================
    var eEd = document.createElement('div'); eEd.id = 'vst-spot-editor'; eEd.className = 'lvst';
    eEd.innerHTML =
      '<div class="lvst-hdr" id="ed-hdr"><span id="ed-title" style="font-size:11px;font-weight:800;color:#fff;letter-spacing:.2px;">Rack del Paneo</span><button type="button" class="lvst-cls" id="ed-cls">×</button></div>' +
      '<div class="se-body" id="ed-body"></div>';
    document.body.appendChild(eEd);
    makeDraggable(eEd, document.getElementById('ed-hdr'));
    bindCloseBtn(eEd, function(){
      eEd.classList.remove('on');
      eEd.style.display = '';
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    });

    var spotBarExtraOpen = false;
    function getSpotActiveKeys(){
      var keys = [];
      PLUGINS.forEach(function(pl){
        if(isPluginActive(pl.key)) keys.push(pl.key);
      });
      return keys;
    }
    function syncSpotBarUI(){
      if(!eEd || !eEd.classList.contains('on')) return;
      var chips = eEd.querySelectorAll('.sr-chip[data-vst-key]');
      chips.forEach(function(ch){
        var k = ch.getAttribute('data-vst-key');
        var pl = PLUGINS.find(function(x){ return x.key === k; });
        var act = isPluginActive(k);
        var win = pl ? document.getElementById(pl.winId) : null;
        var isOpen = !!(win && win.classList.contains('on'));
        ch.classList.toggle('active', act);
        ch.classList.toggle('open', isOpen);
        var pwr = ch.querySelector('.sr-pwr');
        if(pwr) pwr.classList.toggle('on', act);
      });
    }
    function launchSpotVst(key, swapOthers){
      if(swapOthers){
        PLUGINS.forEach(function(pl){
          if(pl.key !== key){
            var ow = document.getElementById(pl.winId);
            if(ow && ow.classList.contains('on')){
              ow.classList.remove('on');
              ow.style.display = '';
            }
          }
        });
      }
      var topHint = 170;
      try{
        var r = eEd.getBoundingClientRect();
        if(r && r.bottom > 40 && r.bottom < (window.innerHeight || 800) - 160){
          topHint = Math.round(r.bottom + 8);
        }
      }catch(_){}
      openPluginWindow(key, false, { top: topHint });
    }
    function renderSpotRackBar(spotId, sp){
      var body = document.getElementById('ed-body');
      if(!body) return;
      body.innerHTML = '';
      var activeKeys = getSpotActiveKeys();
      var presetKeys = Object.keys((sp && sp.cfg) || {}).filter(function(k){ return sp.cfg[k] && sp.cfg[k].on; });
      var primaryKeys = [];
      presetKeys.forEach(function(k){ if(primaryKeys.indexOf(k) < 0) primaryKeys.push(k); });
      activeKeys.forEach(function(k){ if(primaryKeys.indexOf(k) < 0) primaryKeys.push(k); });
      var otherKeys = PLUGINS.map(function(p){ return p.key; }).filter(function(k){ return primaryKeys.indexOf(k) < 0; });

      var mkChip = function(key){
        var pl = PLUGINS.find(function(x){ return x.key === key; });
        if(!pl) return null;
        var chip = document.createElement('div');
        chip.className = 'sr-chip' + (isPluginActive(key) ? ' active' : '');
        chip.setAttribute('data-vst-key', key);
        var pwr = document.createElement('button');
        pwr.type = 'button';
        pwr.className = 'sr-pwr' + (isPluginActive(key) ? ' on' : '');
        pwr.title = 'ON / OFF';
        pwr.addEventListener('click', function(e){
          e.stopPropagation();
          setPluginActive(key, !isPluginActive(key));
          syncSpotBarUI();
        });
        var nm = document.createElement('span');
        nm.textContent = pl.name;
        chip.appendChild(pwr);
        chip.appendChild(nm);
        chip.addEventListener('click', function(){
          if(!isPluginActive(key)) setPluginActive(key, true);
          launchSpotVst(key, true);
        });
        return chip;
      };

      var sub1 = document.createElement('div'); sub1.className = 'sr-sub';
      var s1t = document.createElement('span'); s1t.textContent = 'VSTs Studio de este Paneo (toca para abrir)';
      sub1.appendChild(s1t);
      if(otherKeys.length > 0){
        var bMore = document.createElement('button'); bMore.type = 'button'; bMore.className = 'sr-more-btn';
        bMore.textContent = spotBarExtraOpen ? 'Ocultar +VST' : '+ Añadir VST';
        bMore.onclick = function(){ spotBarExtraOpen = !spotBarExtraOpen; renderSpotRackBar(spotId, sp); clampWinIntoView(eEd); if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25); };
        sub1.appendChild(bMore);
      }
      body.appendChild(sub1);

      var row1 = document.createElement('div'); row1.className = 'sr-chips';
      var list1 = primaryKeys.length ? primaryKeys : ['vumt', 'stereoEnc', 'effector'];
      list1.forEach(function(k){ var c = mkChip(k); if(c) row1.appendChild(c); });
      body.appendChild(row1);

      if(spotBarExtraOpen && otherKeys.length > 0){
        var sub2 = document.createElement('div'); sub2.className = 'sr-sub';
        sub2.textContent = 'Otros Plugins Studio (PC 100% Reales)';
        body.appendChild(sub2);
        var row2 = document.createElement('div'); row2.className = 'sr-chips';
        otherKeys.forEach(function(k){ var c = mkChip(k); if(c) row2.appendChild(c); });
        body.appendChild(row2);
      }

      var acts = document.createElement('div'); acts.className = 'ed-acts';
      var bSave = document.createElement('button'); bSave.type = 'button'; bSave.className = 'ed-act pri'; bSave.textContent = 'Guardar Spot';
      bSave.onclick = function(){ saveCustomSpot(spotId, liveCfg); bSave.textContent = '✓ Guardado'; setTimeout(function(){ bSave.textContent = 'Guardar Spot'; }, 1100); };
      var bRes = document.createElement('button'); bRes.type = 'button'; bRes.className = 'ed-act'; bRes.textContent = 'Restaurar Original';
      bRes.onclick = function(){ resetCustomSpot(spotId); selectPanPreset(spotId); openSpotEditor(spotId); };
      acts.appendChild(bSave); acts.appendChild(bRes); body.appendChild(acts);
      syncSpotBarUI();
    }

    function openSpotEditor(spotId){
      var list = window.__LANDER_PAN_PRESETS || [];
      var sp = list.find(function(x){ return x.id === spotId; });
      if(!sp) return;
      if(currentSpotId !== spotId) selectPanPreset(spotId);
      spotBarExtraOpen = false;
      var titleEl = document.getElementById('ed-title');
      if(titleEl) titleEl.textContent = 'Paneo Studio · ' + sp.name;
      renderSpotRackBar(spotId, sp);
      eEd.style.display = 'block';
      eEd.style.top = '52px';
      eEd.style.left = '12px';
      eEd.classList.add('on');
      bringFront(eEd);
      clampWinIntoView(eEd);
      // Immediately open the primary REAL Studio VST plugin used by this Paneo!
      var activeKeys = getSpotActiveKeys();
      var presetKeys = Object.keys(sp.cfg || {}).filter(function(k){ return sp.cfg[k] && sp.cfg[k].on; });
      var primaryKey = presetKeys[0] || activeKeys[0] || 'vumt';
      launchSpotVst(primaryKey, true);
      setTimeout(function(){
        clampWinIntoView(eEd);
        syncSpotBarUI();
        if(window.__landerReportStealthRects) window.__landerReportStealthRects();
      }, 50);
    }

    function syncPaneosTabSwitches(){
      document.querySelectorAll('#ym-pane-paneos input[data-pan-id]').forEach(function(inp){
        inp.checked = (inp.getAttribute('data-pan-id') === currentSpotId);
      });
    }
    function selectPanPreset(id){
      var list = window.__LANDER_PAN_PRESETS || [];
      var custom = loadCustomMap();
      var sp = list.find(function(x){ return x.id === id; }) || list[0];
      currentSpotId = sp ? sp.id : 'off';
      var raw = (sp && custom[sp.id]) ? custom[sp.id] : (sp ? sp.cfg : {});
      liveCfg = window.__landerMergePanCfg(raw || {});
      syncPaneosTabSwitches();
      commitLive(true, true);
    }
    window.__landerSelectPanPreset = selectPanPreset;
    window.__landerOpenSpotEditor = openSpotEditor;
    window.__landerOpenPluginWin = openPluginWindow;
    window.__landerRefreshPanUI = function(){
      currentSpotId = (typeof P === 'object' && P && P._panPresetId) ? P._panPresetId : 'off';
      liveCfg = window.__landerParsePanCfg();
      syncPaneosTabSwitches();
      syncAllPluginUIs();
      syncPluginTabSwitches();
      syncSpotBarUI();
    };
    var _origSyncFromP = window.__yexSyncVstUIFromP;
    window.__yexSyncVstUIFromP = function(){
      try{ if(_origSyncFromP && window.__landerHookUIMode !== 'stealth-ui') _origSyncFromP(); }catch(_){}
      try{ syncAllPluginUIs(); syncPluginTabSwitches(); syncSpotBarUI(); }catch(_){}
    };

    // =========================================================================
    // Inject Native "Paneos" & "Plugins" Sidebar Tabs Inside #yex-root
    // =========================================================================
    function injectNativeHookTabs(){
      var root = document.getElementById('yex-root');
      if(!root) return false;
      var scroll = root.querySelector('.yx-scroll');
      var navHost = root.querySelector('.ym-side') || root.querySelector('.ym-tabs');
      if(!scroll || !navHost) return false;
      if(document.getElementById('ym-tab-paneos')) return true;

      var mkSvg = function(paths){ return '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">'+paths+'</svg>'; };
      var addGrp = function(parent, title){ var d = document.createElement('div'); d.className = 'ym-grp'; d.textContent = title; parent.appendChild(d); };

      var paneosPane = document.createElement('div'); paneosPane.className = 'ym-pane'; paneosPane.id = 'ym-pane-paneos';
      var hint = document.createElement('div'); hint.className = 'lp-hint'; hint.textContent = 'Switch: activar · VST / 2 toques: abrir plugin Studio real'; paneosPane.appendChild(hint);

      var GROUPS = [
        { title:'En Cabeza & Mono', ids:['mono_panns_1','mono_panns_2','inhead_vumt','inhead_vumt_conc','combinar_atras','inhead_freepan'] },
        { title:'Frente & Laterales', ids:['upfront','upfront_left','upfront_right','left_d','right_d','middle_left','middle_right','left_spot_r','right_spot_rare_r'] },
        { title:'Arriba / Abajo / Especiales', ids:['above_head_direct','under_head_direct','above_head_in_ears','above_left','above_right','above_ears','never_lose'] }
      ];
      var presetMap = {};
      (window.__LANDER_PAN_PRESETS || []).forEach(function(sp){ presetMap[sp.id] = sp; });
      GROUPS.forEach(function(gr){
        addGrp(paneosPane, gr.title);
        gr.ids.forEach(function(pid){
          var sp = presetMap[pid]; if(!sp) return;
          var row = document.createElement('div'); row.className = 'yx-chk-row lp-pan-row'; row.setAttribute('data-pan-row', sp.id);
          var inp = document.createElement('input'); inp.type = 'checkbox'; inp.id = 'chk_pan_' + sp.id; inp.setAttribute('data-pan-id', sp.id); inp.checked = (currentSpotId === sp.id);
          var lbl = document.createElement('label'); lbl.setAttribute('for', inp.id); lbl.textContent = sp.name;
          var openBtn = document.createElement('button'); openBtn.type = 'button'; openBtn.className = 'lp-open-btn'; openBtn.textContent = 'VST'; openBtn.title = 'Abrir plugin Studio real';
          row.appendChild(inp); row.appendChild(lbl); row.appendChild(openBtn);
          inp.addEventListener('change', function(){ if(inp.checked) selectPanPreset(sp.id); else if(currentSpotId === sp.id) selectPanPreset('off'); });
          openBtn.addEventListener('click', function(e){ e.preventDefault(); e.stopPropagation(); openSpotEditor(sp.id); });
          var lastTapAt = 0;
          row.addEventListener('pointerup', function(e){
            if(e.target === inp || (e.target && e.target.closest && e.target.closest('input,button'))) return;
            var now = Date.now();
            if(now - lastTapAt < 380){ lastTapAt = 0; e.preventDefault(); openSpotEditor(sp.id); } else { lastTapAt = now; }
          });
          row.addEventListener('dblclick', function(e){
            if(e.target === inp || (e.target && e.target.closest && e.target.closest('input,button'))) return;
            e.preventDefault(); openSpotEditor(sp.id);
          });
          paneosPane.appendChild(row);
        });
      });

      var pluginsPane = document.createElement('div'); pluginsPane.className = 'ym-pane'; pluginsPane.id = 'ym-pane-plugins';
      var plHint = document.createElement('div'); plHint.className = 'lp-hint'; plHint.textContent = 'Switch: ON/OFF · Abrir / 2 toques: abrir VST Studio'; pluginsPane.appendChild(plHint);
      addGrp(pluginsPane, 'Plugins VST (PC 100% Reales)');
      PLUGINS.forEach(function(pl){
        var row = document.createElement('div'); row.className = 'yx-chk-row lp-pan-row'; row.setAttribute('data-plg-row', pl.key);
        var inp = document.createElement('input'); inp.type = 'checkbox'; inp.id = pl.chkId; inp.checked = isPluginActive(pl.key);
        var lbl = document.createElement('label'); lbl.setAttribute('for', pl.chkId); lbl.textContent = pl.name;
        var openBtn = document.createElement('button'); openBtn.type = 'button'; openBtn.className = 'lp-open-btn'; openBtn.textContent = 'Abrir'; openBtn.title = 'Abrir ' + pl.name;
        row.appendChild(inp); row.appendChild(lbl); row.appendChild(openBtn);
        // 1 toque en switch: activar/desactivar el efecto en vivo sin abrir la ventana
        inp.addEventListener('change', function(){ setPluginActive(pl.key, inp.checked); });
        // 1 toque en Abrir: abrir la ventana del VST Studio inmediatamente
        openBtn.addEventListener('click', function(e){ e.preventDefault(); e.stopPropagation(); openPluginWindow(pl.key, true); });
        // 2 toques en el nombre: abrir la ventana flotante del VST
        var lastTapAt = 0;
        row.addEventListener('pointerup', function(e){
          if(e.target === inp || (e.target && e.target.closest && e.target.closest('input,button'))) return;
          var now = Date.now();
          if(now - lastTapAt < 380){ lastTapAt = 0; e.preventDefault(); openPluginWindow(pl.key, true); } else { lastTapAt = now; }
        });
        row.addEventListener('dblclick', function(e){
          if(e.target === inp || (e.target && e.target.closest && e.target.closest('input,button'))) return;
          e.preventDefault(); openPluginWindow(pl.key, true);
        });
        pluginsPane.appendChild(row);
      });

      scroll.appendChild(paneosPane);
      scroll.appendChild(pluginsPane);

      var tabPaneos = document.createElement('button'); tabPaneos.type = 'button'; tabPaneos.className = 'ym-tab'; tabPaneos.id = 'ym-tab-paneos';
      tabPaneos.innerHTML = mkSvg('<circle cx="12" cy="12" r="9"/><path d="M12 3v4M12 17v4M3 12h4M17 12h4"/><circle cx="12" cy="12" r="2.5"/>') + '<span>Paneos</span>';
      var tabPlugins = document.createElement('button'); tabPlugins.type = 'button'; tabPlugins.className = 'ym-tab'; tabPlugins.id = 'ym-tab-plugins';
      tabPlugins.innerHTML = mkSvg('<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="12" r="2.2"/><circle cx="15" cy="12" r="2.2"/><line x1="9" y1="8" x2="9" y2="9.8"/><line x1="15" y1="8" x2="15" y2="9.8"/>') + '<span>Plugins</span>';

      var activateCustomTab = function(tabEl, paneEl){
        navHost.querySelectorAll('.ym-tab').forEach(function(b){ b.classList.remove('on'); });
        scroll.querySelectorAll('.ym-pane').forEach(function(p){ p.classList.remove('on'); });
        tabEl.classList.add('on'); paneEl.classList.add('on'); scroll.scrollTop = 0;
        if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
      };
      navHost.querySelectorAll('.ym-tab').forEach(function(tb){
        tb.addEventListener('click', function(){ tabPaneos.classList.remove('on'); paneosPane.classList.remove('on'); tabPlugins.classList.remove('on'); pluginsPane.classList.remove('on'); });
      });
      tabPaneos.addEventListener('click', function(){ activateCustomTab(tabPaneos, paneosPane); });
      tabPlugins.addEventListener('click', function(){ activateCustomTab(tabPlugins, pluginsPane); });

      var existingTabs = navHost.querySelectorAll('.ym-tab');
      if(existingTabs.length >= 2 && existingTabs[2]){
        navHost.insertBefore(tabPaneos, existingTabs[2]);
        navHost.insertBefore(tabPlugins, existingTabs[2]);
      } else {
        navHost.appendChild(tabPaneos);
        navHost.appendChild(tabPlugins);
      }

      var qIn = root.querySelector('#ym-q');
      if(qIn){
        qIn.addEventListener('input', function(){
          var q = (qIn.value || '').trim();
          if(q){ paneosPane.classList.remove('on'); pluginsPane.classList.remove('on'); }
          else {
            if(tabPaneos.classList.contains('on')) activateCustomTab(tabPaneos, paneosPane);
            else if(tabPlugins.classList.contains('on')) activateCustomTab(tabPlugins, pluginsPane);
          }
        });
      }
      return true;
    }

    if(!injectNativeHookTabs()){
      setTimeout(injectNativeHookTabs, 120);
      setTimeout(injectNativeHookTabs, 450);
    }

    syncAllPluginUIs();
    syncPluginTabSwitches();

    // =========================================================================
    // v10.35 ALWAYS-VISIBLE PRO >0 dBFS METER BAR (HOOK HEADER STRIP)
    // Scale: -60 dBFS -> 0.0 dBFS (bright marker at 71.4%) -> +24 dBFS OVER ZONE
    // Shows Live Float32 dB, Sticky MAX Hold (with 1-tap RST), Real libopus dB,
    // and clear ✅ PASÓ 0 dB / ⚠️ BAJO 0 dB badge across EVERY Hook tab!
    // =========================================================================
    (function initOver0MeterV1035(){
      if(window.__landerHookEngineOnly || window.__landerOver0MeterInit) return;
      window.__landerOver0MeterInit = true;
      var sessionMaxDb = -80;
      var peakHoldDb = -80;
      var peakHoldAt = 0;

      function ensureOver0Style(){
        if(document.getElementById("lander-over0-css")) return;
        var st = document.createElement("style");
        st.id = "lander-over0-css";
        st.textContent = [
          "#lander-over0-bar{padding:7px 10px 8px 10px;border-bottom:1px solid rgba(255,255,255,0.09);background:linear-gradient(180deg,rgba(10,12,18,0.82),rgba(14,17,24,0.72));flex-shrink:0;font-family:-apple-system,BlinkMacSystemFont,Segoe UI,sans-serif;user-select:none;-webkit-user-select:none;}",
          "#yex-root.ym-min #lander-over0-bar{display:none !important;}",
          ".lo0-top{display:flex;align-items:center;justify-content:space-between;gap:6px;margin-bottom:5px;}",
          ".lo0-badge{font-size:9.5px;font-weight:800;letter-spacing:0.35px;padding:2px 7px;border-radius:999px;background:rgba(148,163,184,0.16);color:#cbd5e1;border:1px solid rgba(148,163,184,0.32);white-space:nowrap;transition:background-color 0.12s,color 0.12s,border-color 0.12s;}",
          ".lo0-badge.over{background:rgba(16,185,129,0.24);color:#4ade80;border-color:rgba(74,222,128,0.70);box-shadow:0 0 10px rgba(74,222,128,0.28);}",
          ".lo0-badge.under{background:rgba(245,158,11,0.20);color:#fcd34d;border-color:rgba(251,191,36,0.52);}",
          ".lo0-nums{display:flex;align-items:center;gap:6px;font-size:9.5px;font-weight:700;font-variant-numeric:tabular-nums;color:#e2e8f0;min-width:0;flex-wrap:wrap;justify-content:flex-end;}",
          ".lo0-nums span{white-space:nowrap;}",
          ".lo0-rst{appearance:none;border:1px solid rgba(255,255,255,0.18);background:rgba(255,255,255,0.08);color:#e2e8f0;font-size:8.5px;font-weight:800;padding:1px 5px;border-radius:5px;cursor:pointer;}",
          ".lo0-rst:active{background:rgba(255,255,255,0.22);}",
          ".lo0-track{position:relative;height:11px;border-radius:6px;background:rgba(255,255,255,0.07);border:1px solid rgba(255,255,255,0.10);overflow:hidden;}",
          ".lo0-overzone{position:absolute;top:0;bottom:0;left:71.43%;right:0;background:linear-gradient(90deg,rgba(74,222,128,0.10),rgba(56,189,248,0.18));pointer-events:none;}",
          ".lo0-fill{position:absolute;top:0;bottom:0;left:0;width:0%;border-radius:5px;background:linear-gradient(90deg,#22c55e 0%,#22c55e 57%,#f59e0b 71.4%,#38bdf8 72%,#4ade80 100%);transition:width 0.08s linear;}",
          ".lo0-zero{position:absolute;top:0;bottom:0;left:71.43%;width:2px;background:#ffffff;box-shadow:0 0 6px rgba(255,255,255,0.9);z-index:3;}",
          ".lo0-pk{position:absolute;top:0;bottom:0;left:0%;width:2px;background:#fef08a;box-shadow:0 0 5px rgba(254,240,138,0.9);z-index:4;opacity:0;}",
          ".lo0-scale{display:flex;justify-content:space-between;align-items:center;font-size:8px;font-weight:700;color:rgba(203,213,225,0.68);margin-top:3px;font-variant-numeric:tabular-nums;}",
          ".lo0-scale .z0{color:#ffffff;font-weight:900;}",
          ".lo0-scale .zp{color:#4ade80;font-weight:800;}"
        ].join("\n");
        (document.head || document.documentElement).appendChild(st);
      }

      function mountOver0Bar(){
        ensureOver0Style();
        if(document.getElementById("lander-over0-bar")) return true;
        var root = document.getElementById("yex-root");
        if(!root) return false;
        var hdr = root.querySelector(".ym-hdr");
        var bar = document.createElement("div");
        bar.id = "lander-over0-bar";
        bar.innerHTML =
          '<div class="lo0-top">' +
            '<span id="lo0-badge" class="lo0-badge">SILENCIO · 0 dB</span>' +
            '<div class="lo0-nums">' +
              '<span id="lo0-live">LIVE -inf</span>' +
              '<span id="lo0-max" style="color:#94a3b8;">MAX -inf</span>' +
              '<span id="lo0-opus" style="color:#38bdf8;">OPUS -inf</span>' +
              '<button type="button" id="lo0-rst" class="lo0-rst" title="Reiniciar pico máximo">RST</button>' +
            '</div>' +
          '</div>' +
          '<div class="lo0-track">' +
            '<div class="lo0-overzone"></div>' +
            '<div id="lo0-fill" class="lo0-fill"></div>' +
            '<div class="lo0-zero" title="Límite estándar Discord 0.0 dBFS"></div>' +
            '<div id="lo0-pk" class="lo0-pk"></div>' +
          '</div>' +
          '<div class="lo0-scale">' +
            '<span>-60</span><span>-36</span><span>-18</span><span>-6</span><span class="z0">0 dB</span><span class="zp">+12</span><span class="zp">+24 dB</span>' +
          '</div>';
        if(hdr && hdr.parentNode){
          hdr.parentNode.insertBefore(bar, hdr.nextSibling);
        } else {
          root.insertBefore(bar, root.firstChild);
        }
        var rstBtn = document.getElementById("lo0-rst");
        if(rstBtn){
          rstBtn.addEventListener("click", function(e){
            e.preventDefault();
            e.stopPropagation();
            sessionMaxDb = -80;
            peakHoldDb = -80;
            peakHoldAt = 0;
            var mxEl = document.getElementById("lo0-max");
            if(mxEl){ mxEl.textContent = "MAX -inf"; mxEl.style.color = "#94a3b8"; }
            var pkEl = document.getElementById("lo0-pk");
            if(pkEl){ pkEl.style.opacity = "0"; }
          });
        }
        if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 40);
        return true;
      }

      function dbToPct(db){
        if(!isFinite(db) || db <= -60) return 0;
        var clamped = Math.max(-60, Math.min(24, db));
        return ((clamped + 60) / 84) * 100;
      }
      function fmtShort(db){
        if(!isFinite(db) || db <= -59.5) return "-inf";
        return (db > 0 ? "+" : "") + db.toFixed(1) + "dB";
      }

      window.__landerUpdateOver0Meter = function(snap){
        try{
          if(!document.getElementById("lander-over0-bar")) mountOver0Bar();
          var badge = document.getElementById("lo0-badge");
          var liveEl = document.getElementById("lo0-live");
          var maxEl = document.getElementById("lo0-max");
          var opusEl = document.getElementById("lo0-opus");
          var fillEl = document.getElementById("lo0-fill");
          var pkEl = document.getElementById("lo0-pk");
          if(!badge || !fillEl || !snap) return;

          var txDb = Number(snap.txDb);
          var shInDb = Number(snap.shakazPeakDb);
          var decDb = Number(snap.shakazDecHoldDb);
          if(!isFinite(decDb)) decDb = Number(snap.shakazDecPeakDb);

          var liveDb = isFinite(txDb) ? txDb : -80;
          if(isFinite(shInDb) && shInDb > liveDb) liveDb = shInDb;

          var now = Date.now();
          if(liveDb >= peakHoldDb){
            peakHoldDb = liveDb;
            peakHoldAt = now;
          } else if(now - peakHoldAt > 1200){
            peakHoldDb = Math.max(liveDb, peakHoldDb - 2.4);
          }
          var bestNow = Math.max(liveDb, isFinite(decDb) ? decDb : -80);
          if(bestNow > sessionMaxDb && bestNow > -59){
            sessionMaxDb = bestNow;
          }

          var passedZero = (liveDb > 0.1) || (isFinite(decDb) && decDb > 0.1) || (peakHoldDb > 0.1);
          var speaking = (liveDb > -52) || (isFinite(decDb) && decDb > -52);

          if(passedZero){
            var shownOver = (isFinite(decDb) && decDb > 0.1) ? decDb : Math.max(liveDb, peakHoldDb);
            badge.className = "lo0-badge over";
            badge.textContent = "✅ PASÓ 0 dB (" + fmtShort(shownOver) + ")";
          } else if(speaking){
            badge.className = "lo0-badge under";
            badge.textContent = "⚠️ BAJO 0 dB (" + fmtShort(liveDb) + ")";
          } else {
            badge.className = "lo0-badge";
            badge.textContent = sessionMaxDb > 0.1 ? ("MAX +" + sessionMaxDb.toFixed(1) + " dB · LISTO") : "SILENCIO · META >0 dB";
          }

          if(liveEl){
            liveEl.textContent = "LIVE " + fmtShort(liveDb);
            liveEl.style.color = liveDb > 0.1 ? "#4ade80" : (liveDb > -12 ? "#fcd34d" : "#e2e8f0");
          }
          if(maxEl){
            maxEl.textContent = "MAX " + fmtShort(sessionMaxDb);
            maxEl.style.color = sessionMaxDb > 0.1 ? "#4ade80" : "#94a3b8";
          }
          if(opusEl){
            var enc = Number(snap.shakazEncoded || 0);
            opusEl.textContent = enc > 0 ? ("OPUS " + fmtShort(decDb)) : "OPUS OFF";
            opusEl.style.color = (enc > 0 && decDb > 0.1) ? "#38bdf8" : "#94a3b8";
          }

          fillEl.style.width = dbToPct(liveDb).toFixed(1) + "%";
          if(pkEl){
            if(peakHoldDb > -58){
              pkEl.style.left = Math.min(99, dbToPct(peakHoldDb)).toFixed(1) + "%";
              pkEl.style.opacity = "1";
              pkEl.style.background = peakHoldDb > 0.1 ? "#4ade80" : "#fef08a";
            } else {
              pkEl.style.opacity = "0";
            }
          }
        }catch(_){}
      };

      if(!mountOver0Bar()){
        setTimeout(mountOver0Bar, 140);
        setTimeout(mountOver0Bar, 500);
      }
      // v12.38: NEVER run 140ms getMeter()+JSON.parse+DOM loop in DC #1 engineOnly mode (Stealth UI polls on demand!)
      if(window.__landerHookUIMode !== "stealth-ui" && !window.__landerHookEngineOnly){
        setInterval(function(){
          if(document.hidden || window.__yex_killed || window.__landerDualDCBg) return;
          if(window.__landerHookBridge && typeof window.__landerHookBridge.getMeter === "function"){
            try{
              var s = JSON.parse(window.__landerHookBridge.getMeter());
              window.__landerUpdateOver0Meter(s);
            }catch(_){}
          }
        }, 140);
      }
    })();
  }catch(e){
    try{ console.warn('[Lander PanVST v10.26]', e); }catch(_){}
  }
})();
  }catch(_){}
})();
})();
