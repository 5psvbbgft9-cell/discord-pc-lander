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
micMuted:false,selfMonitor:false,selfMonitorVol:1,realMonTx:true,rrnoise:0,
opusFEC:true,opusDTX:false,opusComplexity:10,
eqBody:0,eqMud:0,eqPresence:0,eqBite:0,bassGain:0,trebleGain:0,
clipKnee:5,micCombinePos:false,micCombineHaas:false,micCombineWider:false,micCombineInHead:false,
preset1Active:false,preset2Active:false,
krystalEnabled:false,krystalDrive:0,krystalTone:4000,krystalMix:0,
krystalWDrive:0,krystalWTone:5000,krystalWMix:0.5,
debugMode:false,loudMax:false,loudDrive:80,loudPres:8,loudHP:150,antiOvertalk:false,aoDrive:18,aoDensity:0.75,aoCut:6,counterMode:'OFF',aoClipMode:'Hard',aoAutoEq:true,aoSpeed:'Normal',aoAggro:'Normal',aoSide:1.0,
_widerMono:false,_qhRoute:'L+R',_polMode:'off',_pnpJson:''
};
var P_DEFAULTS=Object.assign({useMichSet:false,modVol:100,powerModule:'OFF',eqProOn:true,studioFxOn:false,eqProHP:75,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0},P);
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
function WK_CLIP(){class HybridClipProcessor extends AudioWorkletProcessor{static get parameterDescriptors(){return[{name:'drive',defaultValue:1,minValue:0.01,maxValue:1e6,automationRate:'k-rate'},{name:'hardness',defaultValue:0.5,minValue:0,maxValue:1,automationRate:'k-rate'},{name:'knee',defaultValue:0.2,minValue:0,maxValue:1,automationRate:'k-rate'}];}ft(x){if(x>=3)return 1;if(x<=-3)return -1;var x2=x*x;return x*(27+x2)/(27+9*x2);}sh(x,h,thr,sp,invD){if(x!==x)return 0;if(x>80)x=80;else if(x<-80)x=-80;var ax=x*(x>=0?1.04:0.96);var soft=this.ft(ax*1.12);var ab=ax<0?-ax:ax,hard=ax;if(ab>thr){hard=(ax<0?-1:1)*(thr+sp*this.ft((ab-thr)*invD));if(hard>0.99)hard=0.99;else if(hard<-0.99)hard=-0.99;}var y=soft*(1-h)+hard*h;return y>0.99?0.99:(y<-0.99?-0.99:y);}process(inp,out,par){var i=inp[0],o=out[0];if(!i||!i.length){for(var c=0;c<o.length;c++)o[c].fill(0);return true;}var dv=par.drive[0],iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;if(dv<=1.002){oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var h=par.hardness[0],kn=par.knee[0],thr=Math.max(0.28,0.92-kn*0.42),sp=0.99-thr,invD=1/(sp*Math.max(0.16,0.62-h*0.44)),len=iL.length;for(var k=0;k<len;k++){oL[k]=this.sh(iL[k]*dv,h,thr,sp,invD);if(oR)oR[k]=this.sh((iR?iR[k]:iL[k])*dv,h,thr,sp,invD);}return true;}}registerProcessor('hybrid-clip-processor',HybridClipProcessor);}
function WK_MAX(){class StereoMaxProcessor extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.on=false;this.drv=Math.pow(10,18/20);this.pBoost=1;this.dens=0.75;this.ceil=0.988;this.clipM=1;this.sideG=1.0;this.env=0.01;this.att=1-Math.exp(-1/(0.0015*this.sr));this.rel=1-Math.exp(-1/(0.05*this.sr));this.dcXL=0;this.dcYL=0;this.dcXR=0;this.dcYR=0;this.tCnt=0;this.minSc=1;this.lastGr=0;this.port.onmessage=function(e){var d=e.data;if(!d)return;if(d.on!==undefined)this.on=!!d.on;if(d.driveDb!==undefined)this.drv=Math.pow(10,Math.max(-24,Math.min(48,d.driveDb))/20);if(d.powerBoostDb!==undefined)this.pBoost=Math.pow(10,Math.max(-24,Math.min(36,d.powerBoostDb))/20);if(d.density!==undefined)this.dens=Math.max(0,Math.min(1,d.density));if(d.ceil!==undefined)this.ceil=Math.max(0.15,Math.min(0.996,d.ceil));if(d.clipMode!==undefined)this.clipM=d.clipMode==='Soft'?0:(d.clipMode==='Aggro'?2:1);if(d.sideBoost!==undefined)this.sideG=Math.max(1,Math.min(1.8,d.sideBoost));}.bind(this);}process(inp,out){var i=inp[0],o=out[0];if(!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;if(!this.on){oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var len=iL.length,drv=this.drv*this.pBoost,dens=this.dens,ceil=this.ceil,cm=this.clipM,sg=this.sideG,doSide=sg>1.01,doDens=dens>0.01;var knee=cm===0?ceil*0.58:(cm===2?ceil*0.86:ceil*0.76),span=Math.max(0.02,ceil-knee),invSp=1/span,cmMul=cm===2?1.65:1;var att=this.att,rel=this.rel,env=this.env,minSc=this.minSc,dcXL=this.dcXL,dcYL=this.dcYL,dcXR=this.dcXR,dcYR=this.dcYR;for(var k=0;k<len;k++){var sL=iL[k];if(sL!==sL)sL=0;var sR=iR?iR[k]:sL;if(sR!==sR)sR=0;var xL=sL-dcXL+0.995*dcYL;dcXL=sL;dcYL=xL;var xR=sR-dcXR+0.995*dcYR;dcXR=sR;dcYR=xR;if(doSide){var mid=0.5*(xL+xR),sid=0.5*(xL-xR)*sg;xL=mid+sid;xR=mid-sid;}var aL=xL<0?-xL:xL,aR=xR<0?-xR:xR,pk=aL>aR?aL:aR;env+=(pk-env)*(pk>env?att:rel);var g=drv;if(doDens){if(env>0.0025){var rawG=0.65/(env+0.008);if(rawG<1)rawG=1;if(rawG>14)rawG=14;g*=(1+(rawG-1)*dens);}else{var r0=env*450;if(r0>1)r0=1;g*=(r0*r0);}}xL*=g;xR*=g;var pL=xL<0?-xL:xL,pR=xR<0?-xR:xR,p=pL>pR?pL:pR;if(p>knee){var z=(p-knee)*invSp*cmMul,th=z>=3?1:(z*(27+z*z)/(27+9*z*z)),pOut=knee+span*th;if(pOut>ceil)pOut=ceil;var sc=pOut/p;if(sc<minSc)minSc=sc;xL*=sc;xR*=sc;}oL[k]=xL===xL?xL:0;if(oR)oR[k]=xR===xR?xR:0;}this.env=env;this.minSc=minSc;this.dcXL=dcXL;this.dcYL=dcYL;this.dcXR=dcXR;this.dcYR=dcYR;this.tCnt+=len;if(this.tCnt>=16384){this.tCnt=0;var gr=this.minSc<0.999?20*Math.log10(this.minSc):0;this.minSc=1;if(Math.abs(gr-this.lastGr)>0.25){this.lastGr=gr;try{this.port.postMessage({gr:gr});}catch(_){}}}return true;}}registerProcessor('stereo-max',StereoMaxProcessor);}
function WK_RN(){class RNNoiseLike extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.amount=0;this.enabled=false;this.boostDb=0;this.gateG=0;this.rev=new Uint8Array(256);for(var i=0;i<256;i++){var r=0,v=i;for(var b=0;b<8;b++){r=(r<<1)|(v&1);v>>=1;}this.rev[i]=r;}this.cosT=new Float32Array(128);this.sinT=new Float32Array(128);for(var k=0;k<128;k++){var a=2*Math.PI*k/256;this.cosT[k]=Math.cos(a);this.sinT[k]=Math.sin(a);}this.win=new Float32Array(256);for(var n=0;n<256;n++)this.win[n]=Math.sqrt(0.5*(1-Math.cos(2*Math.PI*(n+0.5)/256)));this.edges=[0,1,2,3,4,5,7,9,12,16,21,28,37,49,65,87,129];this.nB=16;this.noise=new Float32Array(16);this.minA=new Float32Array(16);this.minB=new Float32Array(16);this.pSnr=new Float32Array(16);this.pG=new Float32Array(16);this.bG=new Float32Array(16);this.bG2=new Float32Array(16);this.bE=new Float32Array(16);this.binG=new Float32Array(129);this.pG.fill(1);this.minA.fill(1e9);this.minB.fill(1e9);this.fCnt=0;this.minAge=0;this.vad=0;this.hang=0;this.re=new Float32Array(256);this.im=new Float32Array(256);this.inL=new Float32Array(256);this.outL=new Float32Array(256);this.inR=new Float32Array(256);this.outR=new Float32Array(256);this.pos=0;this.hop=0;var w0=2*Math.PI*80/this.sr,cw=Math.cos(w0),sw=Math.sin(w0),al=sw/1.41421356,a0=1+al;this.hb0=((1+cw)*0.5)/a0;this.hb1=-(1+cw)/a0;this.hb2=this.hb0;this.ha1=(-2*cw)/a0;this.ha2=(1-al)/a0;this.hx1L=0;this.hx2L=0;this.hy1L=0;this.hy2L=0;this.hx1R=0;this.hx2R=0;this.hy1R=0;this.hy2R=0;this.port.onmessage=function(e){if(!e.data)return;var wasOn=this.enabled&&this.amount>0.001;if(e.data.amount!==undefined){this.amount=Math.max(0,Math.min(1,e.data.amount));this.enabled=this.amount>0.001;}if(e.data.enabled!==undefined)this.enabled=!!e.data.enabled&&this.amount>0.001;if(e.data.boostDb!==undefined)this.boostDb=Math.max(0,Math.min(90,e.data.boostDb||0));if(this.enabled&&!wasOn){this.fCnt=0;this.minAge=0;this.vad=0;this.hang=0;this.hop=0;this.outL.fill(0);this.outR.fill(0);this.minA.fill(1e9);this.minB.fill(1e9);this.pG.fill(1);this.pSnr.fill(0);}}.bind(this);}fft(re,im,inv){var N=256,rev=this.rev,cT=this.cosT,sT=this.sinT;for(var i=0;i<N;i++){var j=rev[i];if(i<j){var tr=re[i];re[i]=re[j];re[j]=tr;var ti=im[i];im[i]=im[j];im[j]=ti;}}var sg=inv?1:-1;for(var sz=2;sz<=N;sz<<=1){var hf=sz>>1,st=N/sz;for(var s=0;s<N;s+=sz){for(var k=0;k<hf;k++){var tw=k*st,wr=cT[tw],wi=sg*sT[tw],i1=s+k,i2=i1+hf;var vr=re[i2]*wr-im[i2]*wi,vi=re[i2]*wi+im[i2]*wr;re[i2]=re[i1]-vr;im[i2]=im[i1]-vi;re[i1]+=vr;im[i1]+=vi;}}}if(inv){var iv=1/256;for(var m=0;m<N;m++){re[m]*=iv;im[m]*=iv;}}}runFrame(isSt){var N=256,win=this.win,re=this.re,im=this.im,pos=this.pos,inL=this.inL,outL=this.outL;for(var n=0;n<N;n++){re[n]=inL[(pos+n)&255]*win[n];im[n]=0;}this.fft(re,im,false);var edges=this.edges,nB=this.nB,bE=this.bE,noise=this.noise,minA=this.minA,minB=this.minB,pSnr=this.pSnr,pG=this.pG,bG=this.bG,bG2=this.bG2,invN2=1/65536;for(var b=0;b<nB;b++){var k0=edges[b],k1=edges[b+1],sum=0;for(var k=k0;k<k1;k++){var rk=re[k],ik=im[k];sum+=rk*rk+ik*ik;}bE[b]=(sum/(k1-k0))*invN2;}this.fCnt++;if(this.fCnt<=6){for(var b0=0;b0<nB;b0++){var e0=bE[b0];noise[b0]=this.fCnt===1?(e0*1.15):(noise[b0]*0.6+e0*0.45);if(e0<minA[b0])minA[b0]=e0;if(e0<minB[b0])minB[b0]=e0;}}else{this.minAge++;if(this.minAge>=140){this.minAge=0;for(var bm=0;bm<nB;bm++){var mRef=minA[bm]<minB[bm]?minA[bm]:minB[bm];if(mRef<1e8)noise[bm]=noise[bm]*0.45+(mRef*1.35)*0.55;minA[bm]=minB[bm];minB[bm]=1e9;}}for(var b1=0;b1<nB;b1++){var e1=bE[b1];if(e1<minA[b1])minA[b1]=e1;if(e1<minB[b1])minB[b1]=e1;}}var amt=this.amount,bEx=Math.min(1,this.boostDb/48),eA=Math.min(1,amt*(1+bEx*0.28)),vPow=0,nPow=0,vHit=0;for(var bv=1;bv<=10;bv++){var ebv=bE[bv],nbv=noise[bv]+1e-11;vPow+=ebv;nPow+=nbv;if(ebv>nbv*(2.5+eA*3.2))vHit++;}var vSnr=vPow/(nPow+1e-11),thr=2.0+eA*(3.4+bEx*1.8),rMin=1e-6+eA*eA*(0.0005+bEx*0.0004),vadRaw=0;if(vPow>rMin){vadRaw=(vSnr-thr)/(thr*1.15);if(vHit>=3&&vSnr>thr*0.95)vadRaw=vadRaw<0.75?0.75:vadRaw;if(vadRaw<0)vadRaw=0;else if(vadRaw>1)vadRaw=1;}if(vadRaw>0.24){this.vad+=(vadRaw-this.vad)*0.88;this.hang=Math.round(34-eA*16);}else if(this.hang>0){this.hang--;var hv=this.vad*0.94;this.vad=hv>0.26?hv:0.26;}else{this.vad+=(vadRaw-this.vad)*0.30;}var silGain=1;if(this.vad<0.28){var u=this.vad/0.28;u=u*u*u;var sFl=eA>=0.25?0:Math.pow(10,-(28+eA*60)/20);silGain=sFl+(1-sFl)*u;}var beta=1.0+amt*2.8,gActMin=Math.pow(10,-(8+amt*22)/20);for(var b2=0;b2<nB;b2++){var eb=bE[b2],nb=noise[b2]+1e-11,post=eb/nb;if(this.fCnt>6){if(eb<nb)noise[b2]=nb*0.80+eb*0.20;else if(this.vad<0.25&&post<3.5)noise[b2]=nb*0.955+eb*0.045;var mCap=(minA[b2]<minB[b2]?minA[b2]:minB[b2])*2.8;if(mCap<1e7&&noise[b2]>mCap)noise[b2]=noise[b2]*0.90+mCap*0.10;}var post2=eb/(noise[b2]+1e-11);var xi=0.92*(pG[b2]*pG[b2]*pSnr[b2])+0.08*(post2>1?post2-1:0);if(xi<1e-6)xi=1e-6;pSnr[b2]=post2>120?120:post2;var bBeta=(b2===0||b2>=12)?(beta*1.45):((b2>=1&&b2<=10)?(beta*0.72):beta);var xiEff=xi/bBeta,gW=xiEff/(xiEff+1);var gTgt=(1-amt*0.35)*Math.sqrt(gW)+(amt*0.35)*gW;if(this.vad>0.35&&b2>=1&&b2<=11&&post2>2.0){var prot=(post2-1.4)/2.2;if(prot>1)prot=1;if(prot>gTgt)gTgt=prot;if(b2>=8&&this.vad>0.50&&post2>2.5)gTgt*=(1+amt*0.14);}if(gTgt<gActMin)gTgt=gActMin;gTgt*=silGain;if(gTgt<0.00018)gTgt=0;if(gTgt>1.16)gTgt=1.16;var sm=gTgt>pG[b2]?0.78:0.28;var gSm=pG[b2]+(gTgt-pG[b2])*sm;pG[b2]=gSm;bG[b2]=gSm;}bG2[0]=bG[0]*0.78+bG[1]*0.22;for(var b3=1;b3<nB-1;b3++)bG2[b3]=bG[b3-1]*0.15+bG[b3]*0.70+bG[b3+1]*0.15;bG2[nB-1]=bG[nB-2]*0.22+bG[nB-1]*0.78;var binG=this.binG;for(var b4=0;b4<nB;b4++){var gCur=bG2[b4],kA=edges[b4],kB=edges[b4+1];for(var kk=kA;kk<kB;kk++)binG[kk]=gCur;}binG[0]*=0.25;re[0]*=binG[0];im[0]=0;re[128]*=binG[128];im[128]=0;for(var k2=1;k2<128;k2++){var gk=binG[k2];re[k2]*=gk;im[k2]*=gk;re[256-k2]=re[k2];im[256-k2]=-im[k2];}this.fft(re,im,true);for(var n2=0;n2<N;n2++)outL[(pos+n2)&255]+=re[n2]*win[n2];if(isSt){var inR=this.inR,outR=this.outR;for(var n3=0;n3<N;n3++){re[n3]=inR[(pos+n3)&255]*win[n3];im[n3]=0;}this.fft(re,im,false);re[0]*=binG[0];im[0]=0;re[128]*=binG[128];im[128]=0;for(var k3=1;k3<128;k3++){var gk2=binG[k3];re[k3]*=gk2;im[k3]*=gk2;re[256-k3]=re[k3];im[256-k3]=-im[k3];}this.fft(re,im,true);for(var n4=0;n4<N;n4++)outR[(pos+n4)&255]+=re[n4]*win[n4];}}process(inputs,outputs){var input=inputs[0],output=outputs[0];if(!input||!input.length)return true;var iL=input[0],iR=input.length>1?input[1]:iL,oL=output[0],oR=output.length>1?output[1]:null;if(!iL||!oL)return true;if(!this.enabled||this.amount<=0.001){oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var len=iL.length,isSt=false;if(iR&&iR!==iL){for(var q=0;q<len;q+=16){if(Math.abs(iL[q]-iR[q])>1e-5){isSt=true;break;}}}var inL=this.inL,outL=this.outL,inR=this.inR,outR=this.outR,hb0=this.hb0,hb1=this.hb1,hb2=this.hb2,ha1=this.ha1,ha2=this.ha2;for(var i=0;i<len;i++){var sL=iL[i];if(sL!==sL)sL=0;var fL=hb0*sL+hb1*this.hx1L+hb2*this.hx2L-ha1*this.hy1L-ha2*this.hy2L;this.hx2L=this.hx1L;this.hx1L=sL;this.hy2L=this.hy1L;this.hy1L=fL;var p=this.pos;inL[p]=fL;var yL=outL[p];outL[p]=0;var yR=yL;if(isSt){var sR=iR[i];if(sR!==sR)sR=0;var fR=hb0*sR+hb1*this.hx1R+hb2*this.hx2R-ha1*this.hy1R-ha2*this.hy2R;this.hx2R=this.hx1R;this.hx1R=sR;this.hy2R=this.hy1R;this.hy1R=fR;inR[p]=fR;yR=outR[p];outR[p]=0;}var gT=this.vad>0.22?1:0;this.gateG+=(gT-this.gateG)*(gT>this.gateG?0.06:0.006);if(this.gateG<0.0004)this.gateG=0;oL[i]=yL*this.gateG;if(oR)oR[i]=yR*this.gateG;this.pos=(p+1)&255;this.hop++;if(this.hop>=128){this.hop=0;this.runFrame(isSt);}}return true;}}registerProcessor('rnnoise-processor',RNNoiseLike);}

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
  var mkSt = function(n){ n.channelCount=2; n.channelCountMode='explicit'; n.channelInterpretation='speakers'; return n; };
  var mkMat = function(){
    var inp = mkSt(ctx.createGain()); inp.gain.value = 1;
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
    var dL = ctx.createDelay(0.08); dL.delayTime.value = 0;
    var dR = ctx.createDelay(0.08); dR.delayTime.value = 0;
    sp.connect(dL, 0); sp.connect(dR, 1);
    dL.connect(mg, 0, 0); dR.connect(mg, 0, 1);
    return {sp:sp, mg:mg, dL:dL, dR:dR, inp:sp, out:mg};
  };
  var m1 = mkMat(); // VUMT x StereoEncoder x Psypan(ILD/Width)
  var d1 = mkDel(); // Psypan(X-ITD) + QuickHaas delay
  var m2 = mkMat(); // QuickHaas stereoType 0..3 + Effector(X,Y) matrix
  var d2 = mkDel(); // Effector stereo micro-spread + BL-Precedence delay
  var m3 = mkMat(); // Panipulator 3 x Polarity x BL-Precedence tilt
  var outG = mkSt(ctx.createGain()); outG.gain.value = 1;
  m1.out.connect(d1.inp);
  d1.out.connect(m2.inp);
  var fxFlt = mkSt(ctx.createBiquadFilter()); fxFlt.type = 'allpass'; fxFlt.frequency.value = 1200; fxFlt.Q.value = 0.707;
  var fxShp = mkSt(ctx.createWaveShaper()); fxShp.oversample = 'none'; fxShp.curve = null;
  m2.out.connect(fxFlt);
  fxFlt.connect(fxShp);
  fxShp.connect(d2.inp);
  d2.out.connect(m3.inp);
  m3.out.connect(outG);
  var allNodes = [
    m1.inp,m1.sp,m1.mg,m1.gLL,m1.gRL,m1.gLR,m1.gRR,
    d1.sp,d1.mg,d1.dL,d1.dR,
    m2.inp,m2.sp,m2.mg,m2.gLL,m2.gRL,m2.gLR,m2.gRR,
    fxFlt, fxShp,
    d2.sp,d2.mg,d2.dL,d2.dR,
    m3.inp,m3.sp,m3.mg,m3.gLL,m3.gRL,m3.gLR,m3.gRR,
    outG
  ];
  return {input:m1.inp, output:outG, m1:m1, d1:d1, m2:m2, fxFlt:fxFlt, fxShp:fxShp, d2:d2, m3:m3, nodes:allNodes};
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
    var cl = Math.max(0, Math.min(0.06, isFinite(lSec)?lSec:0));
    var cr = Math.max(0, Math.min(0.06, isFinite(rSec)?rSec:0));
    try{
      if(d.dL.delayTime.setTargetAtTime){ d.dL.delayTime.setTargetAtTime(cl, t0, 0.006); d.dR.delayTime.setTargetAtTime(cr, t0, 0.006); }
      else { d.dL.delayTime.value = cl; d.dR.delayTime.value = cr; }
    }catch(_){ d.dL.delayTime.value = cl; d.dR.delayTime.value = cr; }
  };

  // --- M1: VUMTdeluxe -> StereoEncoder (IEM SN3D) -> GFM Psypan (Width + ILD) ---
  var M1 = [1, 0, 0, 1];
  if(cfg.vumt && cfg.vumt.on){
    var v = cfg.vumt;
    var gL = db2g(v.trimL) * (v.polL ? -1 : 1);
    var gR = db2g(v.trimR) * (v.polR ? -1 : 1);
    var vm = [gL, 0, 0, gR];
    // Mid/Side trim
    var mG = db2g(v.trimMid||0), sG = db2g(v.trimSide||0);
    if(Math.abs(v.trimMid||0) > 0.05 || Math.abs(v.trimSide||0) > 0.05){
      var ms = [0.5*(mG+sG), 0.5*(mG-sG), 0.5*(mG-sG), 0.5*(mG+sG)];
      vm = mul(ms, vm);
    }
    // Klanghelm VUMT deluxe Monitor modes (0.125 = Swap L/R)
    var mon = String(v.monitor||'stereo');
    if(mon === 'swap'){ vm = mul([0,1,1,0], vm); }
    else if(mon === 'left'){ vm = mul([1,0,1,0], vm); }
    else if(mon === 'right'){ vm = mul([0,1,0,1], vm); }
    else if(mon === 'mid' || mon === 'mono'){ vm = mul([0.5,0.5,0.5,0.5], vm); }
    else if(mon === 'side'){ vm = mul([0.5,-0.5,-0.5,0.5], vm); }
    M1 = mul(vm, M1);
  }
  if(cfg.stereoEnc && cfg.stereoEnc.on){
    // Exact IEM StereoEncoder SN3D 2-channel ACN output (ch0=W omnidirectional, ch1=Y lateral dipole)
    var se = cfg.stereoEnc;
    var deg = Math.PI / 180;
    var az0 = (Number(se.az)||0) * deg;
    var el0 = (Number(se.el)||0) * deg;
    var rl0 = (Number(se.roll)||0) * deg;
    var hw  = ((Number(se.width)||0) * 0.5) * deg;
    // Rotate left (+hw) and right (-hw) virtual sources by roll around view axis, then apply el/az
    var calcWY = function(sideSign){
      var aOff = sideSign * hw;
      var azS = az0 + aOff * Math.cos(rl0);
      var elS = Math.max(-Math.PI*0.499, Math.min(Math.PI*0.499, el0 + aOff * Math.sin(rl0)));
      var sn = se.sn3d !== false ? 1.0 : 1.7320508;
      var W = 0.70710678; // balanced pressure W
      var Y = Math.sin(azS) * Math.cos(elS) * sn; // ACN ch1 lateral dipole
      return [W, Y];
    };
    var sL = calcWY(1), sR = calcWY(-1);
    var seMat = [sL[0], sR[0], sL[1], sR[1]];
    M1 = mul(seMat, M1);
  }
  var d1L = 0, d1R = 0;
  if(cfg.psypan && cfg.psypan.on){
    var ps = cfg.psypan;
    var pVal = Math.max(0, Math.min(1, Number(ps.pan!==undefined?ps.pan:0.5)));
    var wVal = Math.max(0, Math.min(1, Number(ps.width!==undefined?ps.width:0.5)));
    var xItd = Math.max(0, Math.min(1, Number(ps.xitd!==undefined?ps.xitd:0.5)));
    // Width collapses or expands stereo image before ILD+ITD panning
    var sideW = wVal * 1.35;
    var wMat = [0.5*(1+sideW), 0.5*(1-sideW), 0.5*(1-sideW), 0.5*(1+sideW)];
    // Constant-power ILD panning + psychoacoustic crossfeed
    var ang = pVal * Math.PI * 0.5;
    var pL = Math.cos(ang) * 1.32;
    var pR = Math.sin(ang) * 1.32;
    var xfeed = (1 - Math.abs(pVal - 0.5)*2) * 0.12;
    var pMat = [pL, xfeed*pL, xfeed*pR, pR];
    M1 = mul(mul(pMat, wMat), M1);
    // Exact ITD micro-delay (0..0.72 ms scaled by x-itd and pan offset from center)
    var itdSec = Math.abs(pVal - 0.5) * 2.0 * xItd * 0.00072;
    if(pVal < 0.5){ d1R += itdSec; } else { d1L += itdSec; }
  }

  // --- D1 + M2: QuickHaas (exact hdelayf + stereoType 0..3) + Effector Stereo ---
  var M2 = [1, 0, 0, 1];
  if(cfg.quickHaas && cfg.quickHaas.on){
    var qh = cfg.quickHaas;
    var qMs = Math.max(-20, Math.min(20, Number(qh.ms)||0));
    var qSec = Math.abs(qMs) / 1000.0;
    var st = Number(qh.stereoType)||0;
    if(st === 1){ d1L += qSec; }
    else if(st === 2){ d1R += qSec; }
    else if(st === 3){
      // stereoType 3 (used in 'never lose'): M/S phase-shifted Haas for maximum presence cut-through
      if(qMs < 0){ d1R += qSec; } else { d1L += qSec; }
      M2 = mul([1.08, -0.22, -0.22, 1.08], M2);
    }else{
      // stereoType 0: standard L/R Haas (negative delays R -> image pulls Left; positive delays L -> image pulls Right)
      if(qMs < 0){ d1R += qSec; } else if(qMs > 0){ d1L += qSec; }
    }
  }

  var d2L = 0, d2R = 0;
  var wantFxType = 'allpass', wantFxFreq = 1200, wantFxQ = 0.707, wantFxGain = 0, wantFxDist = 0;
  if(cfg.effector && cfg.effector.on && !cfg.effector.bypass){
    var ef = cfg.effector;
    var efMode = (ef.mode !== undefined) ? Number(ef.mode) : 7;
    var ex = Math.max(0, Math.min(1, Number(ef.x!==undefined?ef.x:0.5)));
    var ey = Math.max(0, Math.min(1, Number(ef.y!==undefined?ef.y:0.5)));
    var wet = Math.max(0, Math.min(1, Number(ef.mix!==undefined?ef.mix:1)));
    if(efMode === 7){
      // Image-Line Effector Mode 7 (STEREO) — exact skry.txt stereoizer
      var sep = 0.25 + ey * 1.95;
      var tilt = (ex - 0.5) * 2.0;
      var balL = Math.max(0.35, 1.0 - Math.max(0, tilt) * 0.45);
      var balR = Math.max(0.35, 1.0 + Math.min(0, tilt) * 0.45);
      var efMat = [balL*0.5*(1+sep), balL*0.5*(1-sep), balR*0.5*(1-sep), balR*0.5*(1+sep)];
      var mixMat = [(1-wet)+wet*efMat[0], wet*efMat[1], wet*efMat[2], (1-wet)+wet*efMat[3]];
      M2 = mul(mixMat, M2);
      var efDelay = ey * 0.0014 * wet;
      if(tilt >= 0){ d2L += efDelay * (0.35 + 0.65*Math.abs(tilt)); }
      else { d2R += efDelay * (0.35 + 0.65*Math.abs(tilt)); }
    } else if(efMode === 4){
      // FILTER: X = cutoff (120Hz..14kHz), Y = resonance / LP vs HP
      wantFxType = ex < 0.5 ? 'lowpass' : 'highpass';
      wantFxFreq = ex < 0.5 ? (180 * Math.pow(75, ex * 2)) : (120 * Math.pow(55, (ex - 0.5) * 2));
      wantFxQ = 0.7 + ey * 11.0;
    } else if(efMode === 0 || efMode === 1){
      // DISTORTION / LO-FI: X = tone, Y = drive
      wantFxType = efMode === 1 ? 'bandpass' : 'highshelf';
      wantFxFreq = 450 + ex * 6500;
      wantFxQ = efMode === 1 ? (0.8 + ey * 4.0) : 0.707;
      wantFxGain = efMode === 0 ? ((ex - 0.5) * 14) : 0;
      wantFxDist = Math.max(1, 2 + ey * 28 * wet);
    } else if(efMode === 2 || efMode === 3){
      // FLANGING / PHASING: comb / allpass notch + stereo offset
      wantFxType = efMode === 3 ? 'notch' : 'peaking';
      wantFxFreq = 250 + ex * 4800;
      wantFxQ = 1.2 + ey * 9.0;
      wantFxGain = efMode === 2 ? (8 * wet) : 0;
      d2L += (0.0005 + ex * 0.008) * wet;
      d2R += (0.0005 + (1 - ex) * 0.008) * wet;
    } else if(efMode === 5 || efMode === 6){
      // DELAY / REVERB: spacious stereo echo offset + high-shelf air
      wantFxType = 'highshelf';
      wantFxFreq = 3200;
      wantFxGain = (ex - 0.4) * 8 * wet;
      d2L += (0.004 + ex * 0.036) * wet;
      d2R += (0.002 + ey * 0.028) * wet;
      M2 = mul([1.0, 0.22*ey*wet, 0.22*ey*wet, 1.0], M2);
    } else {
      // TRANS / GRAIN / VOX / RING: formant bandpass/peaking sculpture + stereo widening
      wantFxType = 'peaking';
      wantFxFreq = 320 + ex * 3800;
      wantFxQ = 1.5 + ey * 6.0;
      wantFxGain = (ey * 12 - 2) * wet;
      var sSep = 1.0 + ey * 0.8 * wet;
      M2 = mul([0.5*(1+sSep), 0.5*(1-sSep), 0.5*(1-sSep), 0.5*(1+sSep)], M2);
    }
  }
  if(rack.fxFlt){
    try{
      if(rack.fxFlt.type !== wantFxType) rack.fxFlt.type = wantFxType;
      rack.fxFlt.frequency.setTargetAtTime(Math.max(40, Math.min(18000, wantFxFreq)), t0, 0.012);
      rack.fxFlt.Q.setTargetAtTime(Math.max(0.1, Math.min(18, wantFxQ)), t0, 0.012);
      rack.fxFlt.gain.setTargetAtTime(Math.max(-18, Math.min(18, wantFxGain)), t0, 0.012);
    }catch(_){}
  }
  if(rack.fxShp){
    var dKey = wantFxDist > 0.5 ? String(Math.round(wantFxDist)) : '0';
    if(rack._lastFxDistKey !== dKey){
      rack._lastFxDistKey = dKey;
      if(wantFxDist <= 0.5){
        rack.fxShp.curve = null;
      }else{
        var nS = 512, cv = new Float32Array(nS), kD = wantFxDist;
        for(var si = 0; si < nS; si++){
          var xS = (si * 2) / (nS - 1) - 1;
          cv[si] = Math.tanh(xS * kD) / Math.tanh(kD);
        }
        rack.fxShp.curve = cv;
      }
    }
  }

  // --- D2 + M3: BL-Precedence + Panipulator 3 + Polarity ---
  var M3 = [1, 0, 0, 1];
  if(cfg.precedence && cfg.precedence.on){
    var prD = Math.max(-1, Math.min(1, Number(cfg.precedence.delay)||0));
    var prSec = Math.abs(prD) * 0.005;
    if(prD < 0){ d2R += prSec; M3 = mul([1.05, 0, 0, 0.94], M3); }
    else if(prD > 0){ d2L += prSec; M3 = mul([0.94, 0, 0, 1.05], M3); }
    else { M3 = mul([1.04, -0.06, -0.06, 1.04], M3); } // NormalizedDelay 0 = crisp above-ears focus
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
    var pmMix = [
      (1-mix) + mix*pm[0]*og, mix*pm[1]*og,
      mix*pm[2]*og, (1-mix) + mix*pm[3]*og
    ];
    M3 = mul(pmMix, M3);
  }
  if(cfg.polarity && cfg.polarity.on){
    var polM = String(cfg.polarity.mode||'off');
    if(polM === 'l'){ M3 = mul([-1,0,0,1], M3); }
    else if(polM === 'r'){ M3 = mul([1,0,0,-1], M3); }
    else if(polM === 'lr'){ M3 = mul([-1,0,0,-1], M3); }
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
  return !n||n===this._persistentMicSrc||n===this._masterDest||n===this._masterOutBus||n===this._masterSelfMonOpusCeil||n===this._masterSelfMonTxGate||n===this._masterSelfMonListenerCal||n===this._masterSelfMon||n===this._masterSelfMonDest||n===this._masterSelfMonFb||n===this._masterAnchor||n===this._masterProbe;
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
cleanupOldNodes:function(){if(this._micSignalWatchdog){clearInterval(this._micSignalWatchdog);this._micSignalWatchdog=null;}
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
  if(this._panRack&&Array.isArray(this._panRack.nodes)){this._panRack.nodes.forEach(function(n){try{if(n&&n.disconnect)n.disconnect();}catch(_){}});this._panRack=null;}
    this._fastBusNodes=[];
}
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
Object.keys(P).forEach(function(k){var v=P[k];if(typeof v==='number'||typeof v==='boolean'||typeof v==='string')t[k]=v;});
localStorage.setItem('yex_params_v1',JSON.stringify(t));
}catch(e){}
},
loadParams:function(){
try{
var r=localStorage.getItem('yex_params_v1');
if(!r)return;
var s=JSON.parse(r);
if(!s||typeof s!=='object'){throw new Error('bad');}
Object.keys(s).forEach(function(k){if(k in P)P[k]=s[k];});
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
  try{if(typeof this.setPowerModule==='function')this.setPowerModule('OFF');}catch(_){}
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
var dataUrl='data:application/javascript;base64,'+btoa(unescape(encodeURIComponent(src)));
return ctx.audioWorklet.addModule(dataUrl).then(function(){self._workletStatus[name]=true;return true;}).catch(function(){
var blob=new Blob([src],{type:'application/javascript'});
var url=URL.createObjectURL(blob);
return ctx.audioWorklet.addModule(url).then(function(){setTimeout(function(){try{URL.revokeObjectURL(url);}catch(_){}},5000);self._workletStatus[name]=true;return true;}).catch(function(e){self._workletStatus[name]=false;yexErr('worklet '+name,e);return false;});
});
}catch(e){self._workletStatus[name]=false;yexErr('worklet '+name,e);return Promise.resolve(false);}
};
var wlChain=tryAdd(WK_FORCE,'force-2ch').then(function(){return tryAdd(WK_PITCH,'pitch');}).then(function(){return tryAdd(WK_AT,'autotune');}).then(function(){return tryAdd(WK_CLIP,'clipper');}).then(function(){return tryAdd(WK_RN,'rnnoise');}).then(function(){return tryAdd(WK_MAX,'stereo-max');}).then(function(){self._workletsLoaded=true;});
return Promise.race([wlChain,new Promise(function(resolve){setTimeout(function(){self._workletsLoaded=true;resolve();},1500);})]);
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
  var selfMonOpusCeil=st2(ctx.createWaveShaper());
  try{
    var ocLen=4096,ocCurve=new Float32Array(ocLen);
    for(var oci=0;oci<ocLen;oci++){
      var ox=(oci*2)/(ocLen-1)-1;
      var ax=Math.abs(ox);
      var sg=ox<0?-1:1;
      ocCurve[oci]=ax<=0.90?ox:sg*(0.90+0.06*Math.tanh((ax-0.90)/0.06));
    }
    selfMonOpusCeil.curve=ocCurve;
    selfMonOpusCeil.oversample='none';
  }catch(_){}
  var selfMonTxGate=st2(ctx.createGain());selfMonTxGate.gain.value=this._isSelfMonitorTxOpen()?1.0:0.0;
  var initOutVol=(typeof window.__landerDiscordOutputVol==='number'&&isFinite(window.__landerDiscordOutputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordOutputVol)):1.0;
  var selfMonListenerCal=st2(ctx.createGain());selfMonListenerCal.gain.value=0.50*initOutVol;
  var selfMon=st2(ctx.createGain());selfMon.gain.value=P.selfMonitor?Math.max(0,Math.min(2,Number(P.selfMonitorVol!==undefined?P.selfMonitorVol:1))):0;
  var selfMonDest=st2(ctx.createMediaStreamDestination());
  var selfMonFb=st2(ctx.createGain());selfMonFb.gain.value=0;
  var anchor=ctx.createGain();anchor.gain.value=1e-8;
  var probe=ctx.createAnalyser();probe.fftSize=256;
  bus.connect(dest);
  bus.connect(selfMonOpusCeil);
  selfMonOpusCeil.connect(selfMonTxGate);
  selfMonTxGate.connect(selfMonListenerCal);
  selfMonListenerCal.connect(selfMon);
  selfMon.connect(selfMonDest);
  selfMon.connect(selfMonFb);
  selfMonFb.connect(ctx.destination);
  bus.connect(anchor);
  anchor.connect(ctx.destination);
  bus.connect(probe);

  try{
    if(this._masterSelfMonAudio){
      try{this._masterSelfMonAudio.pause();this._masterSelfMonAudio.srcObject=null;this._masterSelfMonAudio.remove();}catch(_){}
    }
    var smA=new Audio();
    smA.__yexOwn=true;
    smA.__landerSelfMonitor=true;
    smA.playsInline=true;
    smA.autoplay=true;
    smA.muted=false;
    smA.volume=1.0;
    try{smA.setAttribute('playsinline','');smA.style.display='none';}catch(_){}
    smA.srcObject=selfMonDest.stream;
    var selfSMBind=this;
    var _smFallbackOn=function(){
      try{
        if(P&&P.selfMonitor&&selfSMBind._masterSelfMonFb&&selfSMBind._masterSelfMonFb.gain){
          selfSMBind._masterSelfMonFb.gain.value=1;
        }
      }catch(_){}
    };
    smA.addEventListener('pause',_smFallbackOn);
    smA.addEventListener('stalled',_smFallbackOn);
    smA.addEventListener('ended',_smFallbackOn);
    if(document.body)document.body.appendChild(smA);
    this._masterSelfMonAudio=smA;
  }catch(_){}

  this._masterCtx=ctx;
  this._masterOutBus=bus;
  this._masterDest=dest;
  this._masterSelfMonOpusCeil=selfMonOpusCeil;
  this._masterSelfMonTxGate=selfMonTxGate;
  this._masterSelfMonListenerCal=selfMonListenerCal;
  this._masterSelfMon=selfMon;
  this._masterSelfMonDest=selfMonDest;
  this._masterSelfMonFb=selfMonFb;
  this._masterAnchor=anchor;
  this._masterProbe=probe;
  try{this._syncSelfMonitor();}catch(_){}
  return {bus:bus,dest:dest,selfMon:selfMon,anchor:anchor,probe:probe};
},
_syncSelfMonitor:function(){
  try{
    // CRITICAL: NEVER touch AudioContext or call getUserMedia inside StealthHookWebView!
    if(window.__landerHookUIMode==='stealth-ui')return;
    this._installEngineVcTxTracker();
    var p=P||{};
    var on=Boolean(p.selfMonitor);
    var vol=on?Math.max(0,Math.min(2.0,Number(p.selfMonitorVol!==undefined?p.selfMonitorVol:1.0))):0;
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
    if(this._masterSelfMonTxGate&&this._masterSelfMonTxGate.gain){
      var gateVal=txOpen?1.0:0.0;
      try{
        this._masterSelfMonTxGate.gain.cancelScheduledValues(t0);
        this._masterSelfMonTxGate.gain.setTargetAtTime(gateVal,t0,txOpen?0.006:0.012);
      }catch(_){this._masterSelfMonTxGate.gain.value=gateVal;}
    }
    if(this._masterSelfMonListenerCal&&this._masterSelfMonListenerCal.gain){
      var outVol=(typeof window.__landerDiscordOutputVol==='number'&&isFinite(window.__landerDiscordOutputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordOutputVol)):1.0;
      var calGain=0.50*outVol;
      try{
        this._masterSelfMonListenerCal.gain.cancelScheduledValues(t0);
        this._masterSelfMonListenerCal.gain.setTargetAtTime(calGain,t0,0.012);
      }catch(_){this._masterSelfMonListenerCal.gain.value=calGain;}
    }
    var gNode=this._masterSelfMon||this.selfMonitorGain;
    if(gNode&&gNode.gain){
      try{
        gNode.gain.cancelScheduledValues(t0);
        gNode.gain.setTargetAtTime(vol,t0,on?0.010:0.015);
      }catch(_){gNode.gain.value=vol;}
    }
    var smA=this._masterSelfMonAudio;
    var fb=this._masterSelfMonFb;
    if(on){
      if(smA){
        var targetStream=this._masterSelfMonDest&&this._masterSelfMonDest.stream;
        if(targetStream&&smA.srcObject!==targetStream){
          try{smA.srcObject=targetStream;}catch(_){}
        }
        smA.muted=false;
        smA.volume=1.0;
        var alreadyPlaying=(!smA.paused&&!smA.ended&&smA.readyState>=2);
        if(alreadyPlaying){
          if(fb&&fb.gain)fb.gain.value=0;
        }else if(!this._smPlayPending){
          // Keep ctx.destination fallback active until smA is verified playing (zero silence gap!)
          if(fb&&fb.gain)fb.gain.value=1;
          this._smPlayPending=true;
          var selfSMP=this;
          try{
            var pr=smA.play();
            if(pr&&typeof pr.then==='function'){
              pr.then(function(){
                selfSMP._smPlayPending=false;
                if(fb&&fb.gain)fb.gain.value=(!smA.paused&&P&&P.selfMonitor)?0:(P&&P.selfMonitor?1:0);
              }).catch(function(){
                selfSMP._smPlayPending=false;
                if(fb&&fb.gain)fb.gain.value=(P&&P.selfMonitor)?1:0;
              });
            }else{
              selfSMP._smPlayPending=false;
              if(fb&&fb.gain)fb.gain.value=(!smA.paused)?0:1;
            }
          }catch(_){
            selfSMP._smPlayPending=false;
            if(fb&&fb.gain)fb.gain.value=1;
          }
        }
      }else if(fb&&fb.gain){
        fb.gain.value=1;
      }
    }else{
      this._smPlayPending=false;
      if(fb&&fb.gain)fb.gain.value=0;
      if(smA&&!smA.paused){try{smA.pause();}catch(_){}}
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
  try{
    if(window.webkit&&window.webkit.messageHandlers&&window.webkit.messageHandlers.landerAudioPull){
      window.webkit.messageHandlers.landerAudioPull.postMessage({op:'reset',slot:s}).then(function(){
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
      self._pushNativeAudioPCM(s,res.b64,res.sr||48000,res.ch||2);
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
_pushNativeAudioPCM:function(slot,b64,sampleRate,channels){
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
    // v10.23 ZERO-GLITCH FAST-BUS: Gain, Power Modules (x2/x10/x24), modVol, LoudMax, Overdrive,
    // SweetChain, Blazin, Yeti, Preset1, 5-band EQ/EQ Pro, Output Routing, Pan X, In-Head Pan,
    // Voice x10b, MP3 A/B, and Self-Monitor ALL run 100% live in-place on native C++ Fast-Bus
    // with ZERO graph teardown and ZERO AudioWorklets! Only specialized FX upgrade atomically.
    if(Math.abs(p.micPitch||0)>0.05)return true;
    if((p.autotune||0)>0.01)return true;
    if((p.rrnoise||0)>0.01)return true;
    if(p.micReverb||p.antiOvertalk||p.studioFxOn||p.krystalEnabled)return true;
    if(p.preset2Active||p.useMichSet)return true;
    if(Math.abs(p.micPosY||0)>0.05||Math.abs(p.micPosZ||0)>0.05)return true;
    if(p.micAutoPan||p.micAutoInHead||p.micAutoDodge||p.micPanToOpponent)return true;
    if(p.micCombinePos||p.micCombineHaas||p.micCombineInHead||p.micCombineWider)return true;
    if(p.micWider||p.micHaas||p.micQuickHaas||p._widerMono)return true;
    if(p._polMode&&p._polMode!=='off')return true;
    if(p._pnpJson&&p._pnpJson.length>2)return true;
  }catch(_){}
  return false;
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
_applyX10ToFastBus:function(){
  try{
    if(!this._isFastBus||!this.engineCtx)return;
    var ctx=this.engineCtx,t0=ctx.currentTime||0,p=P||{};
    var cfg=window.__landerVoiceX10Config||{};
    var x10On=Boolean(cfg.enabled);
    var x10g=x10On?Math.max(1.0,Math.min(10.0,Number(cfg.gain)||1.0)):1.0;
    var x10Od=Boolean(x10On&&cfg.overdrive);

    var pm=p.powerModule||'OFF';
    var pmMult=(pm==='x2')?2.0:((pm==='x10')?10.0:((pm==='x24')?24.0:1.0));
    var mv=(p.modVol!==undefined&&isFinite(p.modVol))?Math.max(0,Math.min(100,Number(p.modVol)))/100.0:1.0;
    var hookDb=isFinite(p.gain)?Math.max(-40,Math.min(60,Number(p.gain))):0;
    var hookLin=Math.pow(10,hookDb/20);
    var modeBoost=1.0;
    if(p.loudMax){modeBoost*=Math.pow(10,Math.max(0,Math.min(48,Number(p.loudDrive)||24))/20);}
    if(p.useOverMode){modeBoost*=Math.max(1.5,Math.min(12.0,(Number(p.micDrive)||20)*0.15));}
    else if(p.useSweetChain){modeBoost*=4.5;}
    else if(p.useBlazin){modeBoost*=Math.pow(10,12/20);}

    var muteMic=Boolean(p.micMutedManual)||(Boolean(p.muteMicOnMp3)&&(this.isMp3Playing||this.isMp3Playing2));
    var totalGain=Math.min(40.0,x10g*pmMult*mv*hookLin*modeBoost);

    if(this._fbMicMuteGain){
      try{this._fbMicMuteGain.gain.cancelScheduledValues(t0);}catch(_){}
      this._fbMicMuteGain.gain.setTargetAtTime(muteMic?0.0:1.0,t0,0.008);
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
      var wantClip=x10Od||Boolean(p.loudMax)||Boolean(p.useOverMode)||(pm==='x10'||pm==='x24');
      var clipKey=wantClip?((x10Od||p.loudMax||p.useOverMode?'H':'S')+':'+Math.round(Math.min(12,Math.max(1.5,x10g))*2)):'OFF';
      if(this._lastFastClipKey!==clipKey){
        this._lastFastClipKey=clipKey;
        this.x10FastShaper.curve=wantClip?this._makeX10Curve(x10Od||Boolean(p.loudMax)||Boolean(p.useOverMode),x10Od?Math.max(1.8,x10g*0.9):1.6):null;
      }
    }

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

    var mp3Base=(Number(p.mp3Vol)||3)*Math.pow(10,(Number(p.mp3DbBoost)||0)/20);
    var doSwap=Boolean(this._swapActive);
    if(this.mp3InputNode){this.mp3InputNode.gain.setTargetAtTime((this.isMp3Playing&&!doSwap)?mp3Base:0,t0,0.015);}
    if(this.mp3InputNode2){this.mp3InputNode2.gain.setTargetAtTime((doSwap&&this.isMp3Playing2)?mp3Base:0,t0,0.015);}
    this._syncSelfMonitor();
  }catch(_){}
},
_engageFastBusFromRaw:function(){
  var self=this;
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._rawStream)return Promise.resolve(null);
  var raw=this._rawStream;
  var liveRaw=raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';});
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
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
_engageDSPFromRaw:function(){
  var self=this;
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._rawStream)return Promise.resolve(null);
  var raw=this._rawStream;
  var liveRaw=raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';});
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
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
_upgradeFromFastBus:function(){
  var self=this;
  if(this._upgradingDSP&&this._upgradePromise)return this._upgradePromise;
  if(!this._isFastBus)return Promise.resolve(this.processedStream||null);
  var raw=this._rawStream;
  var liveRaw=Boolean(raw&&raw.active&&raw.getAudioTracks&&raw.getAudioTracks().some(function(t){return t.readyState==='live';}));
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
    return newStream;
  }).catch(function(){self._upgradingDSP=false;self._upgradePromise=null;return null;});
  return this._upgradePromise;
},
build:function(stream,forceFull){
  var self=this;
  this._rawStream=stream;
  this._dspEngaged=true;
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

    var fMicMuteGain=st2(ctx.createGain());fMicMuteGain.gain.value=1.0;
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
    fVol.gain.value=Math.max(0,Math.min(2.0,initVol));

    // v10.25 FIX: Sum Mic (after mic-only mute gate) + MP3 A + MP3 B BEFORE fGain -> EQ -> fShaper
    // so MP3 audios receive the EXACT same Shakaz / x2 / x10 / x24 / LOUD MAX / Overdrive / EQ / Clip
    // loudness & punch as your voice!
    fSource.connect(fMicMuteGain);
    fMicMuteGain.connect(fGain);
    mp3In.connect(fGain);
    mp3In2.connect(fGain);
    fGain.connect(fHP);
    fHP.connect(fLow);
    fLow.connect(fMid);
    fMid.connect(fPres);
    fPres.connect(fHigh);
    fHigh.connect(fShaper);
    var fPanRack=window.__landerCreatePanRack(ctx);
    var fbRecDest=null;
    try{fbRecDest=ctx.createMediaStreamDestination();fMicMuteGain.connect(fbRecDest);self.micRecordStream=fbRecDest.stream;}catch(_){}
    if(fPan){
      fShaper.connect(fPan);
      fPan.connect(fPanRack.input);
    }else{
      fShaper.connect(fPanRack.input);
    }
    fPanRack.output.connect(fVol);
    fVol.connect(master.bus);
    self._panRack=fPanRack;
    window.__landerApplyPanRack(fPanRack,ctx);

    self._fastBusNodes=[fSource,fMicMuteGain,fGain,fHP,fLow,fMid,fPres,fHigh,fShaper,fPan,mp3In,mp3In2,fVol,fbRecDest].concat(fPanRack.nodes);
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
    window.BienNodes={source:fSource,micSourceGain:fGain,shaper:fShaper,dest:master.dest,n_gain:fGain,n_out:fGain,n_mic_gain:fGain,selfMonitorGain:master.selfMon,_isFastBus:true};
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
var micSourceGain=ctx.createGain();
var x10Shaper=ctx.createWaveShaper();x10Shaper.oversample='none';x10Shaper.curve=null;
var x10PostGain=ctx.createGain();x10PostGain.gain.value=1;
self.x10Shaper=x10Shaper;self.x10PostGain=x10PostGain;self._lastX10OdOn=false;self._lastX10OdGain=1;
source.connect(micSourceGain);
micSourceGain.connect(x10Shaper);
x10Shaper.connect(x10PostGain);
self.micPitchNode=self._fullBuiltWithWorklets?self.createNode(ctx,'pitch-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
self.autoTuneNode=self._fullBuiltWithWorklets?self.createNode(ctx,'autotune-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();
self.micGateNode=self._fullBuiltWithWorklets?self.createNode(ctx,'rnnoise-processor'):(function(){var g=ctx.createGain();g.channelCount=2;g.channelCountMode='explicit';g.channelInterpretation='speakers';return g;})();if(self.micGateNode.port){self.micGateNode.setAmount=function(a){try{self.micGateNode.port.postMessage({amount:a,enabled:a>0.001});}catch(e){}};}x10PostGain.connect(self.micGateNode);self.micGateNode.connect(self.micPitchNode);self.micPitchNode.connect(self.autoTuneNode);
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
self.mp3InputNode.connect(self.micPitchNode);self.mp3InputNode2.connect(self.micPitchNode);
var micRouter=self.createRouterMatrix(ctx);
micRouter.gLL.gain.value=1;micRouter.gLR.gain.value=0;micRouter.gRL.gain.value=0;micRouter.gRR.gain.value=1;
var micUpmix=ctx.createGain();micUpmix.channelCount=2;micUpmix.channelCountMode='explicit';micUpmix.channelInterpretation='speakers';
pitchLP.connect(micUpmix);micUpmix.connect(micRouter.in);
var preamp=ctx.createGain();preamp.gain.value=1;micRouter.out.connect(preamp);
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
var overLimiter=ctx.createDynamicsCompressor();
overLimiter.attack.value=0.001;overLimiter.release.value=0.15;overLimiter.knee.value=0;overLimiter.ratio.value=1;overLimiter.threshold.value=0;
var micAntiAlias=ctx.createBiquadFilter();micAntiAlias.type='lowpass';micAntiAlias.frequency.value=20000;micAntiAlias.Q.value=0.5;
preamp.connect(n_pre);n_pre.connect(n_bass);n_bass.connect(eq1);eq1.connect(eq2);eq2.connect(eq3);eq3.connect(eq4);eq4.connect(eq5);eq5.connect(bassShelf);bassShelf.connect(trebleShelf);trebleShelf.connect(blazinPreamp);blazinPreamp.connect(n_gain);n_gain.connect(overDist);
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
var _lastPx=null,_lastPy=null,_lastPz=null;
self._iosPannerInterval=setInterval(function(){
try{
if(document.hidden||(!P.micAutoPan&&!P.micXMod&&!P.micYMod&&!P.micAutoDodge&&!P.micPanToOpponent&&!P.micPosX&&!P.micPosY&&!P.micPosZ))return;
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
var micDry=_s2(ctx.createGain()),micWet=_s2(ctx.createGain());
micDry.gain.value=1;micWet.gain.value=0;
var micReverb=ctx.createConvolver();micReverb.normalize=false;if(P.micReverb){micReverb.buffer=self.getReverbBuffer(ctx,P.micReverbDecay);}
micStereoFX.out.connect(micReverb);micReverb.connect(micWet);micStereoFX.out.connect(micDry);
var micMergeReverb=_s2(ctx.createGain());
micDry.connect(micMergeReverb);micWet.connect(micMergeReverb);
var noiseSrc={stop:function(){},disconnect:function(){}};var noiseGain=ctx.createGain();noiseGain.gain.value=0;
var n_mic_gain=ctx.createGain();
micMergeReverb.connect(n_mic_gain);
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
var masterLimiter=_s2(ctx.createDynamicsCompressor());
masterLimiter.threshold.value=0;masterLimiter.knee.value=0;masterLimiter.ratio.value=1;masterLimiter.attack.value=0.001;masterLimiter.release.value=0.05;
self.masterMakeup.connect(masterLimiter);
self.finalGain=_s2(ctx.createGain());self.finalGain.gain.value=1;
masterLimiter.connect(self.finalGain);
var loudBypass=_s2(ctx.createGain());loudBypass.gain.value=P.loudMax?0:1;
var loudHP=_s2(ctx.createBiquadFilter());loudHP.type='highpass';loudHP.frequency.value=P.loudHP;loudHP.Q.value=0.7;
var loudPres=_s2(ctx.createBiquadFilter());loudPres.type='peaking';loudPres.frequency.value=2800;loudPres.Q.value=0.8;loudPres.gain.value=P.loudPres;
var loudPre=_s2(ctx.createGain());loudPre.gain.value=Math.pow(10,P.loudDrive/20);
var loudShaper=_s2(ctx.createWaveShaper());loudShaper.curve=self.makeHardClipCurve();loudShaper.oversample='none';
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
self.discordInputVolGain.gain.value=Math.max(0,Math.min(2.0,initFullVol));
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
  var _panActive=Boolean(P&&((P._panPresetId&&P._panPresetId!=='off')||(P._panRackJson&&P._panRackJson.indexOf('"on":true')>=0)));
  if(this._needsFullDSP()&&this._rawStream){this._engageDSPFromRaw();}
  else if(_panActive&&this._rawStream){this._engageFastBusFromRaw();}
  else if(P&&P.selfMonitor){this._syncSelfMonitor();}
  return;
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
var mp3Base=p.mp3Vol*Math.pow(10,p.mp3DbBoost/20);
var doSwap=this._swapActive;
b.n_out.gain.value=1;
var _xCfg=window.__landerVoiceX10Config;
var _x10On=!!(_xCfg&&_xCfg.enabled);
var _x10g=_x10On?Math.max(1.0,Math.min(10.0,Number(_xCfg.gain)||1.0)):1.0;
var _x10Od=!!(_x10On&&_xCfg.overdrive);
var _muteMic=isMuted||(p.muteMicOnMp3&&(this.isMp3Playing||this.isMp3Playing2));
if(_x10Od&&b.x10Shaper){
  var _xStage=Math.sqrt(_x10g);
  b.micSourceGain.gain.value=_muteMic?0:_xStage;
  if(b.x10PostGain)b.x10PostGain.gain.value=_muteMic?0:_xStage;
  if(!this._lastX10OdOn||Math.abs((this._lastX10OdGain||1)-_x10g)>0.02){
    b.x10Shaper.curve=this.makeX10OverdriveCurve(_x10g);
    this._lastX10OdOn=true;this._lastX10OdGain=_x10g;
  }
}else{
  b.micSourceGain.gain.value=_muteMic?0:_x10g;
  if(b.x10PostGain)b.x10PostGain.gain.value=1;
  if(b.x10Shaper&&this._lastX10OdOn){b.x10Shaper.curve=null;this._lastX10OdOn=false;}
}
if(this.masterLimiter){this.masterLimiter.threshold.value=0;this.masterLimiter.ratio.value=1;this.masterLimiter.knee.value=0;}
if(p.micReverb&&b.micReverb&&!b.micReverb.buffer&&this.engineCtx){try{b.micReverb.buffer=this.getReverbBuffer(this.engineCtx,p.micReverbDecay);}catch(_){}}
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
b.overDist.curve=this._curves.overDist;b.overLimiter.ratio.value=4;b.overLimiter.threshold.value=-6;b.overLimiter.knee.value=p.clipKnee;b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.12;b.n_gain.gain.value=Math.min(p.micDrive,80)*0.15;b.eq4.gain.value=6;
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
if(b.micReverb&&b.micStereoFX&&b.micStereoFX.out&&b.micWet&&b.micDry&&this.engineCtx){
  var rvbT0=this.engineCtx.currentTime||0;
  if(p.micReverb){
    var rvbDc=Math.max(0.2,Math.min(4.0,Math.round((Number(p.micReverbDecay)||1.2)*4)/4));
    if(!b.micReverb.buffer||b.micReverb.normalize!==false||this.lastDecay===null||Math.abs(this.lastDecay-rvbDc)>0.12){
      try{
        var oldRvb=b.micReverb;
        var nwRvb=this.engineCtx.createConvolver();nwRvb.normalize=false;
        nwRvb.buffer=this.getReverbBuffer(this.engineCtx,rvbDc);
        b.micStereoFX.out.connect(nwRvb);nwRvb.connect(b.micWet);
        b.micReverb=nwRvb;
        if(oldRvb&&oldRvb!==nwRvb){try{b.micStereoFX.out.disconnect(oldRvb);}catch(_){}try{oldRvb.disconnect();}catch(_){}}
      }catch(_){}
    }
    var rvbVol=Math.max(0,Math.min(5,Number(p.micReverbVol!==undefined?p.micReverbVol:0.75)));
    var rvbWetG=Math.min(1.8,rvbVol*0.65);
    var rvbDryG=Math.max(0.55,1-rvbVol*0.12);
    try{b.micDry.gain.cancelScheduledValues(rvbT0);b.micDry.gain.setTargetAtTime(rvbDryG,rvbT0,0.02);}catch(_){b.micDry.gain.value=rvbDryG;}
    try{b.micWet.gain.cancelScheduledValues(rvbT0);b.micWet.gain.setTargetAtTime(rvbWetG,rvbT0,0.02);}catch(_){b.micWet.gain.value=rvbWetG;}
  }else{
    try{b.micWet.gain.cancelScheduledValues(rvbT0);b.micWet.gain.setTargetAtTime(0,rvbT0,0.015);}catch(_){b.micWet.gain.value=0;}
    try{b.micDry.gain.cancelScheduledValues(rvbT0);b.micDry.gain.setTargetAtTime(1,rvbT0,0.015);}catch(_){b.micDry.gain.value=1;}
  }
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
  this._stopNativeAudioNodes(null,true);
  if(this._mp3Audio)this._mp3Audio.pause();
  if(this._mp3Audio2)this._mp3Audio2.pause();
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
  this._stopNativeAudioNodes(2,true);
  if(this._mp3Audio2)this._mp3Audio2.pause();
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
html+=UI.row('selfMonitorVol',P.selfMonitorVol.toFixed(3),0,2,P.selfMonitorVol,'vol','0.01');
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
if(NEED_IOS_FIX){setTimeout(function(){C.applyIOSFix();},800);}try{(function __yexMinimalV6(){if(window.__yexMinInit)return;var root=document.getElementById('yex-root');if(!root)return;window.__yexMinInit=true;['yex-glass-css','yex-studio-css','yex-min-css'].forEach(function(i){var e=document.getElementById(i);if(e)e.remove();});var DEF={acc:'\x23e6ecf8',base:'\x230a0c12',card:'\x23ffffff',txt:'\x23f4f6fb',bdr:'\x23ffffff',op:0.74,blur:24,cardOp:0.06,rad:20,bgMode:'none',bgUrl:'',bgOp:0.60,bgBlur:0,bgBr:0.82,bgSat:1.08,bgFit:'cover',bgSpd:1,bgPause:false};var CFG=Object.assign({},DEF);try{var sv=JSON.parse(localStorage.getItem('yex_min_cfg_v5')||'{}');if(sv&&typeof sv==='object')CFG=Object.assign({},DEF,sv);}catch(_){}var saveCfg=function(){try{localStorage.setItem('yex_min_cfg_v5',JSON.stringify(CFG));}catch(_){}};var hexRgb=function(h){h=(h||'').replace(new RegExp('^\x23'),'').trim();if(h.length===3)h=h[0]+h[0]+h[1]+h[1]+h[2]+h[2];if(h.length!==6)return '230,236,248';var n=parseInt(h,16);if(isNaN(n))return '230,236,248';return ((n>>16)&255)+','+((n>>8)&255)+','+(n&255);};var normHex=function(v){v=(v||'').trim().replace(new RegExp('^\x23'),'');if(/^[0-9a-fA-F]{3}$/.test(v))v=v[0]+v[0]+v[1]+v[1]+v[2]+v[2];if(/^[0-9a-fA-F]{6}$/.test(v))return '\x23'+v.toLowerCase();return null;};var st=document.createElement('style');st.id='yex-min-css';st.textContent=['\x23yex-root{position:fixed!important;top:14px;left:8px;width:374px!important;max-width:calc(100vw - 14px)!important;height:584px!important;max-height:calc(100vh - 28px)!important;background:transparent!important;backdrop-filter:blur(var(--ym-blur,24px)) saturate(145\x25)!important;-webkit-backdrop-filter:blur(var(--ym-blur,24px)) saturate(145\x25)!important;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.15)!important;border-radius:var(--ym-rad,20px)!important;box-shadow:0 24px 64px rgba(0,0,0,0.62),inset 0 1px 0 rgba(255,255,255,0.16)!important;color:var(--ym-txt,rgb(244,246,251))!important;font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text","Inter","Segoe UI",sans-serif!important;overflow:hidden!important;display:flex!important;flex-direction:column!important;padding:0!important;box-sizing:border-box!important;isolation:isolate!important;transition:width 0.24s cubic-bezier(0.22,1,0.36,1),height 0.24s cubic-bezier(0.22,1,0.36,1),border-radius 0.24s ease!important;}','\x23yex-root.ym-max{width:calc(100vw - 12px)!important;height:calc(100vh - 20px)!important;left:6px!important;top:10px!important;}','\x23yex-root.ym-min{width:236px!important;height:42px!important;border-radius:999px!important;}','\x23yex-root.ym-min .ym-shell{display:none!important;}','\x23yex-root:not(.ym-min) .ym-pill{display:none!important;}','\x23yex-root .yx-head,\x23fpx-bar{display:none!important;}','\x23ym-bg-wrap{position:absolute!important;top:0!important;left:0!important;right:0!important;bottom:0!important;width:100\x25!important;height:100\x25!important;z-index:0!important;pointer-events:none!important;overflow:hidden!important;border-radius:var(--ym-rad,20px)!important;-webkit-clip-path:inset(0 round var(--ym-rad,20px))!important;clip-path:inset(0 round var(--ym-rad,20px))!important;opacity:var(--ym-bg-op,0.60);}','\x23yex-root.ym-min \x23ym-bg-wrap{border-radius:999px!important;-webkit-clip-path:inset(0 round 999px)!important;clip-path:inset(0 round 999px)!important;}','\x23ym-bg-wrap img,\x23ym-bg-wrap video,\x23ym-bg-wrap canvas{position:absolute!important;margin:0!important;padding:0!important;border:none!important;max-width:none!important;max-height:none!important;display:none;filter:blur(var(--ym-bg-blur,0px)) brightness(var(--ym-bg-br,0.82)) saturate(var(--ym-bg-sat,1.08));}','\x23ym-bg-wrap.bg-cover img,\x23ym-bg-wrap.bg-cover video{object-fit:cover!important;}','\x23ym-bg-wrap.bg-contain img,\x23ym-bg-wrap.bg-contain video{object-fit:contain!important;width:100\x25!important;height:100\x25!important;left:0!important;top:0!important;transform:none!important;}','\x23ym-tint{position:absolute!important;top:0!important;left:0!important;right:0!important;bottom:0!important;z-index:1!important;pointer-events:none!important;border-radius:inherit!important;background:linear-gradient(180deg,rgba(var(--ym-base-rgb,10,12,18),calc(var(--ym-op,0.74) * 0.92)),rgba(var(--ym-base-rgb,10,12,18),var(--ym-op,0.74)));}','.ym-shell{position:relative;z-index:2;display:flex;flex-direction:column;height:100\x25;width:100\x25;overflow:hidden;box-sizing:border-box;}','.ym-pill{position:relative;z-index:2;display:flex;align-items:center;justify-content:space-between;gap:6px;height:42px;padding:0 6px 0 12px;box-sizing:border-box;cursor:grab;touch-action:none;user-select:none;-webkit-user-select:none;}','.ym-pdot{width:7px;height:7px;border-radius:50\x25;background:rgb(233,179,43);box-shadow:0 0 8px currentColor;flex-shrink:0;}','.ym-plbl{font-size:11px;font-weight:600;color:var(--ym-txt);letter-spacing:0.3px;white-space:nowrap;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-pdb{font-size:10px;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc);min-width:38px;text-align:right;font-variant-numeric:tabular-nums;font-weight:600;}','.ym-pbtns{display:flex;align-items:center;gap:2px;}','.ym-hdr{display:flex;align-items:center;justify-content:space-between;gap:8px;height:44px;padding:0 10px 0 14px;border-bottom:1px solid rgba(var(--ym-bdr-rgb),0.09);background:rgba(var(--ym-base-rgb),0.20);cursor:move;touch-action:none;user-select:none;-webkit-user-select:none;flex-shrink:0;position:relative;}','.ym-brand{display:flex;align-items:center;gap:8px;min-width:0;}','.ym-bname{font-size:12.5px;font-weight:700;letter-spacing:0.35px;color:var(--ym-txt);white-space:nowrap;text-shadow:0 1px 4px rgba(0,0,0,0.45);}','.ym-by{font-weight:400;opacity:0.55;margin-right:2px;}','.ym-acts{display:flex;align-items:center;gap:3px;flex-shrink:0;}','.ym-ibtn{width:28px;height:28px;border-radius:8px;border:1px solid transparent;background:transparent;color:var(--ym-txt);opacity:0.74;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0;transition:all 0.16s ease;}','.ym-ibtn:active,.ym-ibtn.act{opacity:1;background:rgba(var(--ym-card-rgb),0.12);border-color:rgba(var(--ym-bdr-rgb),0.14);}','.ym-ibtn.on-g{opacity:1;background:rgba(16,185,129,0.22);border-color:rgba(52,211,153,0.38);color:rgb(52,211,153);}','.ym-ibtn.on-r{opacity:1;background:rgba(244,63,94,0.22);border-color:rgba(251,113,133,0.38);color:rgb(251,113,133);}','.ym-pop{position:absolute;top:42px;right:10px;width:166px;background:rgba(var(--ym-base-rgb),0.96);backdrop-filter:blur(22px);-webkit-backdrop-filter:blur(22px);border:1px solid rgba(var(--ym-bdr-rgb),0.16);border-radius:13px;padding:5px;display:none;flex-direction:column;gap:2px;z-index:40;box-shadow:0 16px 40px rgba(0,0,0,0.65);}','.ym-pop.on{display:flex;}','.ym-pop button{width:100\x25;background:transparent;border:none;color:var(--ym-txt);padding:8px 10px;border-radius:8px;font-size:11px;font-weight:500;cursor:pointer;text-align:left;}','.ym-pop button:active{background:rgba(var(--ym-card-rgb),0.12);}','.ym-pop button.dng{color:rgb(251,113,133);}','.ym-body{flex:1;min-height:0;display:flex;flex-direction:row;overflow:hidden;}','.ym-side{width:66px;flex-shrink:0;display:flex;flex-direction:column;gap:5px;padding:9px 6px;border-right:1px solid rgba(var(--ym-bdr-rgb),0.09);background:rgba(var(--ym-base-rgb),0.26);overflow-y:auto;box-sizing:border-box;}','.ym-side::-webkit-scrollbar{display:none;}','.ym-tab{position:relative;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;height:52px;padding:4px 2px;border-radius:11px;border:1px solid transparent;background:transparent;color:var(--ym-txt);opacity:0.54;font-size:9.5px;font-weight:600;letter-spacing:0.2px;cursor:pointer;transition:all 0.18s cubic-bezier(0.22,1,0.36,1);text-align:center;flex-shrink:0;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-tab.on{opacity:1;color:var(--ym-acc);background:rgba(var(--ym-acc-rgb),0.14);border-color:rgba(var(--ym-acc-rgb),0.28);box-shadow:inset 0 1px 0 rgba(255,255,255,0.12),0 4px 14px rgba(0,0,0,0.22);}','.ym-tab.on::before{content:"";position:absolute;left:0;top:11px;bottom:11px;width:2.5px;border-radius:0 3px 3px 0;background:var(--ym-acc);box-shadow:0 0 8px rgba(var(--ym-acc-rgb),0.75);}','.ym-col{flex:1;min-width:0;display:flex;flex-direction:column;overflow:hidden;}','.ym-srch{display:none;align-items:center;gap:6px;margin:8px 9px 2px 9px;padding:6px 10px;background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04));border:1px solid rgba(var(--ym-bdr-rgb),0.12);border-radius:10px;flex-shrink:0;}','.ym-srch.on{display:flex;}','.ym-srch input{flex:1;min-width:0;background:transparent;border:none;outline:none;color:var(--ym-txt);font-size:11px;font-family:inherit;}','.ym-srch input::placeholder{color:var(--ym-txt);opacity:0.42;}','.ym-srch-x{background:transparent;border:none;color:var(--ym-txt);opacity:0.65;font-size:14px;cursor:pointer;padding:0 2px;display:none;}','\x23yex-root .yx-scroll{flex:1;overflow-y:auto;padding:8px 9px 12px 9px!important;margin:0!important;}','\x23yex-root .yx-scroll::-webkit-scrollbar{width:2.5px;}','\x23yex-root .yx-scroll::-webkit-scrollbar-track{background:transparent;}','\x23yex-root .yx-scroll::-webkit-scrollbar-thumb{background:rgba(var(--ym-bdr-rgb),0.22);border-radius:4px;}','.ym-pane{display:none;animation:ymIn 0.16s ease;}','.ym-pane.on{display:block;}','@keyframes ymIn{from{opacity:0;transform:translateX(4px);}to{opacity:1;transform:none;}}','.ym-grp{font-size:9px;font-weight:700;text-transform:uppercase;letter-spacing:1.3px;color:var(--ym-txt);opacity:0.48;margin:13px 0 6px 3px;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-grp:first-child{margin-top:2px;}','\x23yex-root .yx-box,\x23yex-root .yx-sec{display:none!important;}','\x23yex-root .yx-row{background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.10)!important;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06)!important;border-radius:12px!important;padding:8px 10px!important;margin-bottom:5px!important;display:flex!important;flex-wrap:wrap!important;align-items:center!important;justify-content:space-between!important;gap:4px!important;}','\x23yex-root .yx-lbl{order:1!important;width:auto!important;flex:1!important;color:var(--ym-txt)!important;font-size:10.5px!important;font-weight:500!important;font-family:inherit!important;opacity:0.94;text-shadow:0 1px 3px rgba(0,0,0,0.45)!important;}','\x23yex-root .yx-val,\x23yex-root .yx-val-long{order:2!important;width:auto!important;min-width:0!important;padding:1px 6px!important;margin:0!important;background:rgba(var(--ym-base-rgb),0.36)!important;border:1px solid rgba(var(--ym-bdr-rgb),0.08)!important;border-radius:6px!important;color:var(--ym-acc)!important;font-size:10px!important;font-weight:600!important;font-family:ui-monospace,SFMono-Regular,monospace!important;font-variant-numeric:tabular-nums!important;text-align:right!important;}','\x23yex-root input[type=range]{order:3!important;flex:1 0 100\x25!important;width:100\x25!important;height:16px!important;margin:4px 0 0 0!important;background:transparent!important;border:none!important;overflow:visible!important;-webkit-appearance:none!important;appearance:none!important;}','\x23yex-root input[type=range]::-webkit-slider-runnable-track{height:3.5px!important;border-radius:99px!important;background:linear-gradient(to right,var(--ym-acc) 0\x25,var(--ym-acc) var(--value,0\x25),rgba(var(--ym-bdr-rgb),0.18) var(--value,0\x25),rgba(var(--ym-bdr-rgb),0.18) 100\x25)!important;}','\x23yex-root input[type=range]::-webkit-slider-thumb{-webkit-appearance:none!important;width:13px!important;height:13px!important;border-radius:50\x25!important;background:white!important;margin-top:-5px!important;box-shadow:0 1px 6px rgba(0,0,0,0.5),0 0 0 1.5px rgba(var(--ym-acc-rgb),0.45)!important;border:none!important;}','\x23yex-root .yx-sel{order:2!important;flex:1.25!important;background:rgba(var(--ym-base-rgb),0.74)!important;border:1px solid rgba(var(--ym-bdr-rgb),0.16)!important;color:var(--ym-txt)!important;border-radius:8px!important;padding:5px 7px!important;font-size:10.5px!important;font-weight:500!important;}','\x23yex-root .yx-chk-row{display:flex!important;flex-direction:row-reverse!important;align-items:center!important;justify-content:space-between!important;background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.10)!important;box-shadow:inset 0 1px 0 rgba(255,255,255,0.06)!important;border-radius:12px!important;padding:8px 10px!important;margin-bottom:5px!important;gap:8px!important;}','\x23yex-root .yx-chk-row label{color:var(--ym-txt)!important;font-size:10.5px!important;font-weight:500!important;flex:1!important;cursor:pointer!important;opacity:0.94;text-shadow:0 1px 3px rgba(0,0,0,0.45)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]{-webkit-appearance:none!important;appearance:none!important;width:35px!important;height:19px!important;border-radius:99px!important;background:rgba(var(--ym-bdr-rgb),0.18)!important;border:none!important;position:relative!important;margin:0!important;flex-shrink:0!important;transition:all 0.2s ease!important;cursor:pointer!important;}','\x23yex-root .yx-chk-row input[type=checkbox]::after{content:""!important;position:absolute!important;top:2px!important;left:2px!important;width:15px!important;height:15px!important;border-radius:50\x25!important;background:white!important;box-shadow:0 1px 4px rgba(0,0,0,0.42)!important;transition:transform 0.2s cubic-bezier(0.22,1,0.36,1)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]:checked{background:var(--ym-acc)!important;box-shadow:0 0 10px rgba(var(--ym-acc-rgb),0.38)!important;}','\x23yex-root .yx-chk-row input[type=checkbox]:checked::after{transform:translateX(16px)!important;}','\x23yex-root .yx-btns{gap:5px!important;margin-bottom:6px!important;}','\x23yex-root .yx-btns button{background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04))!important;border:1px solid rgba(var(--ym-bdr-rgb),0.13)!important;color:var(--ym-txt)!important;border-radius:10px!important;padding:8px 8px!important;font-size:10.5px!important;font-weight:600!important;transition:all 0.15s ease!important;}','\x23yex-root .yx-btns button:active{transform:scale(0.97)!important;}','\x23yex-root .yx-btns button.gx-on{background:rgba(var(--ym-acc-rgb),0.18)!important;color:var(--ym-acc)!important;border-color:rgba(var(--ym-acc-rgb),0.45)!important;}','\x23yex-root input[type=file]{width:100\x25!important;background:rgba(var(--ym-card-rgb),var(--ym-card-op))!important;border:1px dashed rgba(var(--ym-bdr-rgb),0.24)!important;color:var(--ym-txt)!important;border-radius:10px!important;padding:7px!important;font-size:10px!important;box-sizing:border-box!important;}','\x23mp3Name,\x23mp3Name2{color:var(--ym-acc)!important;font-size:10px!important;margin-top:4px!important;opacity:0.88!important;}','.ym-g2{display:grid;grid-template-columns:1fr 1fr;gap:5px;margin-bottom:6px;}','.ym-vst{display:flex;align-items:center;justify-content:space-between;background:rgba(var(--ym-card-rgb),var(--ym-card-op));border:1px solid rgba(var(--ym-bdr-rgb),0.10);box-shadow:inset 0 1px 0 rgba(255,255,255,0.06);border-radius:11px;padding:9px 10px;color:var(--ym-txt);font-size:10.5px;font-weight:600;cursor:pointer;transition:all 0.16s ease;}','.ym-vst.on{background:rgba(var(--ym-acc-rgb),0.16);border-color:rgba(var(--ym-acc-rgb),0.42);color:var(--ym-acc);}','.ym-vdot{width:6px;height:6px;border-radius:50\x25;background:rgba(var(--ym-bdr-rgb),0.28);}','.ym-vst.on .ym-vdot{background:var(--ym-acc);box-shadow:0 0 8px rgba(var(--ym-acc-rgb),0.8);}','.ym-crow{display:flex;align-items:center;justify-content:space-between;gap:6px;background:rgba(var(--ym-card-rgb),var(--ym-card-op));border:1px solid rgba(var(--ym-bdr-rgb),0.10);border-radius:11px;padding:7px 9px;margin-bottom:5px;}','.ym-crow span{font-size:10.5px;font-weight:500;color:var(--ym-txt);opacity:0.92;flex:1;text-shadow:0 1px 3px rgba(0,0,0,0.45);}','.ym-cctl{display:flex;align-items:center;gap:5px;}','.ym-chex{width:62px;background:rgba(var(--ym-base-rgb),0.55);border:1px solid rgba(var(--ym-bdr-rgb),0.15);border-radius:7px;color:var(--ym-txt);font-family:ui-monospace,SFMono-Regular,monospace;font-size:10px;padding:4px 5px;text-align:center;outline:none;}','.ym-cpick{width:24px;height:22px;border:1px solid rgba(var(--ym-bdr-rgb),0.22);border-radius:6px;background:transparent;padding:0;cursor:pointer;}','.ym-url{display:flex;gap:5px;margin-bottom:5px;}','.ym-url input{flex:1;min-width:0;background:rgba(var(--ym-base-rgb),0.55);border:1px solid rgba(var(--ym-bdr-rgb),0.14);color:var(--ym-txt);border-radius:9px;padding:7px 8px;font-size:10.5px;outline:none;}','.ym-btn{background:rgba(var(--ym-card-rgb),calc(var(--ym-card-op) + 0.04));border:1px solid rgba(var(--ym-bdr-rgb),0.13);color:var(--ym-txt);border-radius:9px;padding:7px 10px;font-size:10px;font-weight:600;cursor:pointer;white-space:nowrap;}','.ym-btn.acc{background:rgba(var(--ym-acc-rgb),0.16);border-color:rgba(var(--ym-acc-rgb),0.40);color:var(--ym-acc);}','.ym-bgst{font-size:9.5px;color:var(--ym-acc);opacity:0.85;margin:3px 0 6px 2px;}','.ym-foot{padding:7px 9px;border-top:1px solid rgba(var(--ym-bdr-rgb),0.08);background:rgba(var(--ym-base-rgb),0.18);display:flex;align-items:center;gap:8px;flex-shrink:0;}','\x23yex-root \x23micLevelMeter{flex:1!important;margin:0!important;padding:4px 8px!important;border-radius:8px!important;border:1px solid rgba(var(--ym-bdr-rgb),0.12)!important;font-size:10px!important;font-family:ui-monospace,SFMono-Regular,monospace!important;font-weight:600!important;background:rgba(var(--ym-card-rgb),0.05)!important;}','\x23pv-wider,\x23quickhaas,\x23pnp,\x23polarity{border-radius:16px!important;backdrop-filter:blur(22px)!important;-webkit-backdrop-filter:blur(22px)!important;border:1px solid rgba(255,255,255,0.16)!important;box-shadow:0 20px 54px rgba(0,0,0,0.65)!important;}','\x23yex-prio-btn,\x23yex-deaf-btn{backdrop-filter:blur(16px)!important;-webkit-backdrop-filter:blur(16px)!important;border:1px solid rgba(255,255,255,0.28)!important;font-family:-apple-system,sans-serif!important;}','\x23yex-prio-btn.ym-hide,\x23yex-deaf-btn.ym-hide{display:none!important;}'].join('\n');document.head.appendChild(st);var ic=function(p,sz){sz=sz||14;return '<svg width="'+sz+'" height="'+sz+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">'+p+'</svg>';};var TABS=[{lbl:'Saturar',svg:ic('<polygon points="13 2 3 14 12 14 11 22 21 10 12 10 13 2"/>',15)},{lbl:'Stereo',svg:ic('<circle cx="12" cy="12" r="9"/><path d="M8 12a4 4 0 0 1 8 0"/><circle cx="12" cy="12" r="1.5"/>',15)},{lbl:'Voz',svg:ic('<line x1="4" y1="21" x2="4" y2="14"/><line x1="4" y1="10" x2="4" y2="3"/><line x1="12" y1="21" x2="12" y2="12"/><line x1="12" y1="8" x2="12" y2="3"/><line x1="20" y1="21" x2="20" y2="16"/><line x1="20" y1="12" x2="20" y2="3"/>',15)},{lbl:'MP3',svg:ic('<path d="M9 18V5l12-2v13"/><circle cx="6" cy="18" r="3"/><circle cx="18" cy="16" r="3"/>',15)},{lbl:'Estilo',svg:ic('<circle cx="12" cy="12" r="9"/><circle cx="9.5" cy="9.5" r="1"/><circle cx="14.5" cy="9.5" r="1"/><circle cx="9.5" cy="14.5" r="1"/><circle cx="14.5" cy="14.5" r="1"/>',15)}];var scroll=root.querySelector('.yx-scroll');if(!scroll)return;var meter=document.getElementById('micLevelMeter');var led=document.getElementById('yex-stereoLed');var ledWrap=led?led.parentNode:null;var panes=[];for(var pi=0;pi<5;pi++){var pn=document.createElement('div');pn.className='ym-pane';panes.push(pn);}var addGrp=function(pane,title){var d=document.createElement('div');d.className='ym-grp';d.textContent=title;pane.appendChild(d);};var mv=function(pane,ids){ids.forEach(function(id){var el=document.getElementById(id);if(!el)return;var row=el;while(row&&row.parentNode&&row.parentNode!==scroll)row=row.parentNode;if(row&&row.parentNode===scroll)pane.appendChild(row);});};addGrp(panes[0],'Loud Max');mv(panes[0],['loudMax','loudDrive','loudPres','loudHP']);addGrp(panes[0],'Ganancia y Modos');mv(panes[0],['gain','useOverMode','useSweetChain','useBlazin']);addGrp(panes[0],'Clipper y Saturacion');mv(panes[0],['clipHardness','clipKnee','micDrive']);addGrp(panes[0],'Krystal');mv(panes[0],['krystalEnabled','krystalDrive','krystalTone','krystalMix','krystalWDrive','krystalWTone','krystalWMix']);var VSTS=[{id:'pv-wider',lbl:'Wider'},{id:'quickhaas',lbl:'Quick Haas'},{id:'pnp',lbl:'Panipulator'},{id:'polarity',lbl:'Polarity'}];addGrp(panes[1],'Modulos Stereo (VST)');var vgrid=document.createElement('div');vgrid.className='ym-g2';VSTS.forEach(function(v){var b=document.createElement('button');b.className='ym-vst';b.dataset.vst=v.id;b.innerHTML='<span>'+v.lbl+'</span><span class="ym-vdot"></span>';b.onclick=function(){var ob=document.querySelector('\x23fpx-bar button[data-t="'+v.id+'"]');if(ob)ob.click();syncVst();};vgrid.appendChild(b);});panes[1].appendChild(vgrid);addGrp(panes[1],'Salida y Presets');mv(panes[1],['outputRouting','micPreset','micCombinePos','micCombineHaas','micCombineInHead']);addGrp(panes[1],'Espacio 3D y Paneo');mv(panes[1],['micPosX','micPosY','micPosZ','micInHeadPan','micAutoPan','micXMod','micXModSpeed','micYMod','micYModSpeed','micAutoInHead','micAutoInHeadSpeed','micAutoDodge','micPanToOpponent']);addGrp(panes[1],'Opus / Stereo Red');mv(panes[1],['bitrate','opusFEC','opusDTX','opusComplexity']);addGrp(panes[2],'Microfono y Limpieza');mv(panes[2],['micMutedManual','micYetiClassic','rrnoise','selfMonitor','selfMonitorVol']);addGrp(panes[2],'Ecualizador');mv(panes[2],['eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain','btnPreset1']);addGrp(panes[2],'Pitch y Autotune');mv(panes[2],['pitchMode','micPitch','pitchSmooth','autotune','autotuneSpeed']);addGrp(panes[2],'Reverb y Gate');mv(panes[2],['micReverb','micReverbVol','micReverbDecay','micReverbCounter','micReverbCounterThreshold']);addGrp(panes[3],'Reproductor A');mv(panes[3],['mp3Loader','btnPlayMp3','mp3Vol','mp3DbBoost','muteMicOnMp3','autoStopMp3OnMute']);addGrp(panes[3],'Grabadora');mv(panes[3],['btnRecordMic']);addGrp(panes[3],'Reproductor B (Anti-Mute)');mv(panes[3],['mp3Player2Enabled','mp3Loader2','btnPlayMp32']);var mkSl=function(id,lbl,min,max,step,val,unit){return '<div class="yx-row"><div class="yx-val" id="yv-'+id+'">'+val+(unit||'')+'</div><input type="range" id="ym-'+id+'" min="'+min+'" max="'+max+'" step="'+step+'" value="'+val+'"><div class="yx-lbl">'+lbl+'</div></div>';};var mkCol=function(k,lbl){return '<div class="ym-crow"><span>'+lbl+'</span><div class="ym-cctl"><input type="text" class="ym-chex" id="yh-'+k+'" maxlength="7" spellcheck="false"><input type="color" class="ym-cpick" id="yc-'+k+'"></div></div>';};panes[4].innerHTML='<div class="ym-grp">Colores a tu gusto</div>'+mkCol('acc','Acento')+mkCol('base','Fondo panel')+mkCol('card','Tarjetas')+mkCol('txt','Texto')+mkCol('bdr','Bordes')+'<div class="ym-grp">Transparencia y Cristal</div>'+mkSl('op','Opacidad panel (0 = transparente)',0,100,1,Math.round(CFG.op*100),'\x25')+mkSl('blur','Desenfoque glass',0,40,1,CFG.blur,'px')+mkSl('cardOp','Opacidad tarjetas',0,85,1,Math.round(CFG.cardOp*100),'\x25')+mkSl('rad','Redondeo bordes',8,30,1,CFG.rad,'px')+'<div class="ym-grp">Fondo (Imagen / GIF / Video)</div><div class="yx-row"><div class="yx-lbl">Tipo</div><select id="ym-bgMode" class="yx-sel"><option value="none">Ninguno (Cristal)</option><option value="media">Imagen / GIF / Video</option><option value="ambient">Movimiento sutil</option></select></div><div style="margin-bottom:5px;"><input type="file" id="ym-bgFile" accept="image/*,video/*"><div class="ym-bgst" id="ym-bgSt">Sin archivo cargado</div></div><div class="ym-url"><input type="url" id="ym-bgUrl" placeholder="URL directa (.mp4, .gif, .jpg...)"><button class="ym-btn acc" id="ym-bgUrlGo">Usar</button></div><div class="ym-g2"><button class="ym-btn" id="ym-bgPlay">Pausar / Play</button><button class="ym-btn" id="ym-bgClr">Quitar fondo</button></div>'+mkSl('bgOp','Opacidad fondo',0,100,1,Math.round(CFG.bgOp*100),'\x25')+mkSl('bgBlur','Desenfoque fondo',0,24,1,CFG.bgBlur,'px')+mkSl('bgBr','Brillo fondo',15,150,1,Math.round(CFG.bgBr*100),'\x25')+mkSl('bgSat','Saturacion fondo',0,200,1,Math.round(CFG.bgSat*100),'\x25')+mkSl('bgSpd','Velocidad video',0.25,2,0.05,CFG.bgSpd,'x')+'<div class="yx-row"><div class="yx-lbl">Ajuste</div><select id="ym-bgFit" class="yx-sel"><option value="cover">Cubrir completo</option><option value="contain">Contener</option></select></div><div class="ym-grp">Sistema</div><div class="yx-chk-row"><input type="checkbox" id="ymShowPills"><label for="ymShowPills">Botones flotantes extra</label></div>';mv(panes[4],['debugMode']);var rstWrap=document.createElement('div');rstWrap.style.marginTop='8px';rstWrap.innerHTML='<button class="ym-btn" id="ym-thmRst" style="width:100\x25;">Restablecer estilo</button>';panes[4].appendChild(rstWrap);[].slice.call(scroll.children).forEach(function(ch){if(ch===meter||ch===ledWrap||(ch.classList&&ch.classList.contains('yx-sec')))return;panes[0].appendChild(ch);});if(ledWrap)ledWrap.remove();scroll.innerHTML='';panes.forEach(function(p){scroll.appendChild(p);});var bgWrap=document.createElement('div');bgWrap.id='ym-bg-wrap';bgWrap.className='bg-cover';bgWrap.innerHTML='<canvas id="ym-bg-cvs"></canvas><img id="ym-bg-img" alt=""><video id="ym-bg-vid" muted loop playsinline webkit-playsinline autoplay></video>';var tint=document.createElement('div');tint.id='ym-tint';var pill=document.createElement('div');pill.className='ym-pill';pill.innerHTML='<span class="ym-pdot" id="ym-pdot"></span><span class="ym-plbl"><span class="ym-by">by</span> lander</span><span class="ym-pdb" id="ym-pdb">-inf</span><div class="ym-pbtns"><button class="ym-ibtn" id="ym-p-prio" title="Prioridad">'+ic('<path d="M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>',13)+'</button><button class="ym-ibtn" id="ym-p-deaf" title="Fake Deafen">'+ic('<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>',13)+'</button><button class="ym-ibtn" id="ym-p-exp" title="Abrir">'+ic('<polyline points="6 9 12 15 18 9"/>',14)+'</button></div>';var shell=document.createElement('div');shell.className='ym-shell';var hdr=document.createElement('div');hdr.className='ym-hdr';hdr.innerHTML='<div class="ym-brand" id="ym-brand"><span class="ym-bname"><span class="ym-by">by</span> lander</span></div><div class="ym-acts"><button class="ym-ibtn" id="ym-a-srch" title="Buscar">'+ic('<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/>',14)+'</button><button class="ym-ibtn" id="ym-a-prio" title="Prioridad">'+ic('<path d="M12 1a3 3 0 0 0-3 3v8a3 3 0 0 0 6 0V4a3 3 0 0 0-3-3z"/><path d="M19 10v2a7 7 0 0 1-14 0v-2"/>',14)+'</button><button class="ym-ibtn" id="ym-a-deaf" title="Fake Deafen">'+ic('<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>',14)+'</button><button class="ym-ibtn" id="ym-a-min" title="Minimizar">'+ic('<line x1="6" y1="12" x2="18" y2="12"/>',15)+'</button><button class="ym-ibtn" id="ym-a-more" title="Menu">'+ic('<circle cx="5" cy="12" r="1.4"/><circle cx="12" cy="12" r="1.4"/><circle cx="19" cy="12" r="1.4"/>',14)+'</button></div><div class="ym-pop" id="ym-pop"><button id="ym-m-ss">Forzar Stereo</button><button id="ym-m-max">Maximizar / Normal</button><button id="ym-m-dbg">Debug</button><button id="ym-m-rst">Resetear audio</button><button class="dng" id="ym-m-kill">Apagar Hook</button></div>';var brand=hdr.querySelector('\x23ym-brand');if(led){led.style.width='7px';led.style.height='7px';led.style.flexShrink='0';led.style.boxShadow='0 0 8px rgba(255,255,255,0.28)';brand.insertBefore(led,brand.firstChild);}var bodyWrap=document.createElement('div');bodyWrap.className='ym-body';var sideBar=document.createElement('div');sideBar.className='ym-side';sideBar.innerHTML=TABS.map(function(t,i){return '<button class="ym-tab" data-ti="'+i+'">'+t.svg+'<span>'+t.lbl+'</span></button>';}).join('');var colWrap=document.createElement('div');colWrap.className='ym-col';var srchBar=document.createElement('div');srchBar.className='ym-srch';srchBar.innerHTML=ic('<circle cx="11" cy="11" r="7"/><line x1="20" y1="20" x2="16.2" y2="16.2"/>',13)+'<input id="ym-q" type="text" placeholder="Buscar control..."><button class="ym-srch-x" id="ym-qx">\u00D7</button>';var foot=document.createElement('div');foot.className='ym-foot';if(meter)foot.appendChild(meter);colWrap.appendChild(srchBar);colWrap.appendChild(scroll);colWrap.appendChild(foot);bodyWrap.appendChild(sideBar);bodyWrap.appendChild(colWrap);shell.appendChild(hdr);shell.appendChild(bodyWrap);root.appendChild(bgWrap);root.appendChild(tint);root.appendChild(pill);root.appendChild(shell);var bgImg=bgWrap.querySelector('\x23ym-bg-img'),bgVid=bgWrap.querySelector('\x23ym-bg-vid'),bgCvs=bgWrap.querySelector('\x23ym-bg-cvs');bgVid.__yexOwn=true;bgVid.muted=true;bgVid.loop=true;bgVid.playsInline=true;var curObjUrl=null,rafId=0,bgRO=null;var fitBgMedia=function(){var rw=root.clientWidth||374,rh=root.clientHeight||584;var fit=CFG.bgFit||'cover';bgWrap.className=fit==='contain'?'bg-contain':'bg-cover';var pad=(CFG.bgBlur||0)*2+8;var applyEl=function(el,mw,mh){if(!el||el.style.display==='none')return;if(fit==='contain'||!mw||!mh){el.style.width='100\x25';el.style.height='100\x25';el.style.left='0';el.style.top='0';el.style.transform='none';return;}var boxR=rw/rh,medR=mw/mh,w,h;if(medR>boxR){h=rh+pad;w=Math.ceil(h*medR)+pad;}else{w=rw+pad;h=Math.ceil(w/medR)+pad;}el.style.width=w+'px';el.style.height=h+'px';el.style.left='50\x25';el.style.top='50\x25';el.style.transform='translate(-50\x25,-50\x25)';};applyEl(bgImg,bgImg.naturalWidth,bgImg.naturalHeight);applyEl(bgVid,bgVid.videoWidth,bgVid.videoHeight);};bgImg.addEventListener('load',fitBgMedia);bgVid.addEventListener('loadedmetadata',fitBgMedia);bgVid.addEventListener('loadeddata',fitBgMedia);bgVid.addEventListener('canplay',fitBgMedia);bgVid.addEventListener('resize',fitBgMedia);window.addEventListener('resize',fitBgMedia);try{if(window.ResizeObserver){bgRO=new ResizeObserver(fitBgMedia);bgRO.observe(root);}}catch(_){}var stopAnim=function(){if(rafId){cancelAnimationFrame(rafId);rafId=0;}};window.__yexBgStop=function(){stopAnim();if(bgRO){try{bgRO.disconnect();}catch(_){}bgRO=null;}window.removeEventListener('resize',fitBgMedia);try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}if(curObjUrl){try{URL.revokeObjectURL(curObjUrl);}catch(_){}curObjUrl=null;}};var startAmbient=function(){stopAnim();if(CFG.bgMode!=='ambient')return;bgCvs.width=200;bgCvs.height=300;bgCvs.style.width='100\x25';bgCvs.style.height='100\x25';bgCvs.style.left='0';bgCvs.style.top='0';var cx=bgCvs.getContext('2d');if(!cx)return;var t0=performance.now();var tick=function(now){if(window.__yex_killed){stopAnim();return;}rafId=requestAnimationFrame(tick);if(document.hidden||CFG.bgPause)return;var dt=(now-t0)*0.0004*(CFG.bgSpd||1);var W=bgCvs.width,H=bgCvs.height;cx.clearRect(0,0,W,H);var rgb=hexRgb(CFG.acc);var g1=cx.createRadialGradient(W*(0.5+0.32*Math.sin(dt)),H*(0.3+0.22*Math.cos(dt*0.8)),8,W*0.5,H*0.35,W*0.9);g1.addColorStop(0,'rgba('+rgb+',0.42)');g1.addColorStop(1,'rgba('+rgb+',0)');cx.fillStyle=g1;cx.fillRect(0,0,W,H);var g2=cx.createRadialGradient(W*(0.5+0.3*Math.cos(dt*0.7)),H*(0.75+0.18*Math.sin(dt*1.1)),8,W*0.5,H*0.75,W*0.85);g2.addColorStop(0,'rgba('+rgb+',0.24)');g2.addColorStop(1,'rgba('+rgb+',0)');cx.fillStyle=g2;cx.fillRect(0,0,W,H);};rafId=requestAnimationFrame(tick);};var openDB=function(cb){try{if(!window.indexedDB)return cb(null);var rq=indexedDB.open('yex_studio_bg_db',1);rq.onupgradeneeded=function(){var db=rq.result;if(!db.objectStoreNames.contains('m'))db.createObjectStore('m');};rq.onsuccess=function(){cb(rq.result);};rq.onerror=function(){cb(null);};}catch(_){cb(null);}};var saveMediaDB=function(blob,kind,name){openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readwrite');tx.objectStore('m').put({blob:blob,kind:kind,name:name},'bg');}catch(_){}});};var clearMediaDB=function(){openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readwrite');tx.objectStore('m').delete('bg');}catch(_){}});};var setBgSt=function(t){var el=root.querySelector('\x23ym-bgSt');if(el)el.textContent=t;};var showMedia=function(url,kind,label){if(curObjUrl&&curObjUrl!==url){try{URL.revokeObjectURL(curObjUrl);}catch(_){}}if(url&&url.indexOf('blob:')===0)curObjUrl=url;stopAnim();bgCvs.style.display='none';if(kind==='video'){bgImg.style.display='none';bgImg.removeAttribute('src');bgVid.src=url;bgVid.style.display='block';bgVid.playbackRate=CFG.bgSpd||1;if(!CFG.bgPause)bgVid.play().catch(function(){});}else{try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}bgVid.style.display='none';bgImg.src=url;bgImg.style.display='block';}setBgSt(label||'Fondo activo');fitBgMedia();setTimeout(fitBgMedia,120);};var syncBgMode=function(){if(CFG.bgMode==='none'){stopAnim();bgCvs.style.display='none';bgImg.style.display='none';bgVid.style.display='none';try{bgVid.pause();}catch(_){}}else if(CFG.bgMode==='media'){stopAnim();bgCvs.style.display='none';if(bgVid.src&&bgVid.style.display==='block'){bgVid.playbackRate=CFG.bgSpd||1;if(CFG.bgPause)bgVid.pause();else bgVid.play().catch(function(){});}fitBgMedia();}else{bgImg.style.display='none';bgVid.style.display='none';try{bgVid.pause();}catch(_){}bgCvs.style.display='block';startAmbient();}};var applyTheme=function(){var s=root.style;s.setProperty('--ym-acc',CFG.acc);s.setProperty('--ym-acc-rgb',hexRgb(CFG.acc));s.setProperty('--ym-base-rgb',hexRgb(CFG.base));s.setProperty('--ym-card-rgb',hexRgb(CFG.card));s.setProperty('--ym-txt',CFG.txt);s.setProperty('--ym-bdr-rgb',hexRgb(CFG.bdr));s.setProperty('--ym-op',String(CFG.op));s.setProperty('--ym-blur',CFG.blur+'px');s.setProperty('--ym-card-op',String(CFG.cardOp));s.setProperty('--ym-rad',CFG.rad+'px');s.setProperty('--ym-bg-op',String(CFG.bgOp));s.setProperty('--ym-bg-blur',CFG.bgBlur+'px');s.setProperty('--ym-bg-br',String(CFG.bgBr));s.setProperty('--ym-bg-sat',String(CFG.bgSat));if(bgVid.src)bgVid.playbackRate=CFG.bgSpd||1;syncBgMode();fitBgMedia();};var syncStyleInputs=function(){['acc','base','card','txt','bdr'].forEach(function(k){var cp=root.querySelector('\x23yc-'+k),hx=root.querySelector('\x23yh-'+k);if(cp)cp.value=CFG[k];if(hx)hx.value=CFG[k].toUpperCase();});var sls=[['op',Math.round(CFG.op*100),'\x25'],['blur',CFG.blur,'px'],['cardOp',Math.round(CFG.cardOp*100),'\x25'],['rad',CFG.rad,'px'],['bgOp',Math.round(CFG.bgOp*100),'\x25'],['bgBlur',CFG.bgBlur,'px'],['bgBr',Math.round(CFG.bgBr*100),'\x25'],['bgSat',Math.round(CFG.bgSat*100),'\x25'],['bgSpd',CFG.bgSpd,'x']];sls.forEach(function(it){var el=root.querySelector('\x23ym-'+it[0]),vl=root.querySelector('\x23yv-'+it[0]);if(el){el.value=it[1];el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');}if(vl)vl.textContent=it[1]+it[2];});var bm=root.querySelector('\x23ym-bgMode');if(bm)bm.value=CFG.bgMode;var bf=root.querySelector('\x23ym-bgFit');if(bf)bf.value=CFG.bgFit;var bu=root.querySelector('\x23ym-bgUrl');if(bu)bu.value=CFG.bgUrl||'';};['acc','base','card','txt','bdr'].forEach(function(k){var cp=root.querySelector('\x23yc-'+k),hx=root.querySelector('\x23yh-'+k);if(cp)cp.addEventListener('input',function(){CFG[k]=cp.value;if(hx)hx.value=cp.value.toUpperCase();applyTheme();saveCfg();});if(hx)hx.addEventListener('input',function(){var nh=normHex(hx.value);if(nh){CFG[k]=nh;if(cp)cp.value=nh;applyTheme();saveCfg();}});});var bindSl=function(id,prop,div,unit){var el=root.querySelector('\x23ym-'+id),vl=root.querySelector('\x23yv-'+id);if(!el)return;var fn=function(){var v=parseFloat(el.value);CFG[prop]=div?v/div:v;if(vl)vl.textContent=v+(unit||'');el.style.setProperty('--value',((v-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');applyTheme();saveCfg();};el.addEventListener('input',fn);el.addEventListener('change',fn);};bindSl('op','op',100,'\x25');bindSl('blur','blur',0,'px');bindSl('cardOp','cardOp',100,'\x25');bindSl('rad','rad',0,'px');bindSl('bgOp','bgOp',100,'\x25');bindSl('bgBlur','bgBlur',0,'px');bindSl('bgBr','bgBr',100,'\x25');bindSl('bgSat','bgSat',100,'\x25');bindSl('bgSpd','bgSpd',0,'x');var bmSel=root.querySelector('\x23ym-bgMode');if(bmSel)bmSel.onchange=function(){CFG.bgMode=bmSel.value;applyTheme();saveCfg();};var bfSel=root.querySelector('\x23ym-bgFit');if(bfSel)bfSel.onchange=function(){CFG.bgFit=bfSel.value;applyTheme();saveCfg();};var bgFile=root.querySelector('\x23ym-bgFile');if(bgFile)bgFile.onchange=function(e){var f=e.target.files&&e.target.files[0];if(!f)return;var kind=(f.type||'').indexOf('video')===0?'video':'image';var u=URL.createObjectURL(f);CFG.bgMode='media';CFG.bgUrl='';CFG.bgPause=false;if(bmSel)bmSel.value='media';showMedia(u,kind,(kind==='video'?'Video: ':'Imagen: ')+f.name);saveMediaDB(f,kind,f.name);saveCfg();applyTheme();e.target.value='';};root.querySelector('\x23ym-bgUrlGo').onclick=function(){var u=(root.querySelector('\x23ym-bgUrl').value||'').trim();if(!u)return;var kind=/\.(mp4|webm|mov|m4v)(\?|$)/i.test(u)?'video':'image';CFG.bgMode='media';CFG.bgUrl=u;CFG.bgPause=false;if(bmSel)bmSel.value='media';clearMediaDB();showMedia(u,kind,'URL activa ('+kind+')');saveCfg();applyTheme();};root.querySelector('\x23ym-bgPlay').onclick=function(){CFG.bgPause=!CFG.bgPause;if(bgVid.src){if(CFG.bgPause)bgVid.pause();else bgVid.play().catch(function(){});}saveCfg();};root.querySelector('\x23ym-bgClr').onclick=function(){CFG.bgMode='none';CFG.bgUrl='';clearMediaDB();if(curObjUrl){try{URL.revokeObjectURL(curObjUrl);}catch(_){}curObjUrl=null;}try{bgVid.pause();bgVid.removeAttribute('src');}catch(_){}bgImg.removeAttribute('src');setBgSt('Fondo quitado');syncStyleInputs();applyTheme();saveCfg();};root.querySelector('\x23ym-thmRst').onclick=function(){CFG=Object.assign({},DEF);clearMediaDB();setBgSt('Sin archivo cargado');syncStyleInputs();applyTheme();saveCfg();};root.addEventListener('touchstart',function(){if(CFG.bgMode==='media'&&bgVid.src&&bgVid.paused&&!CFG.bgPause)bgVid.play().catch(function(){});},{passive:true});if(CFG.bgMode==='media'){if(CFG.bgUrl){var uk=/\.(mp4|webm|mov|m4v)(\?|$)/i.test(CFG.bgUrl)?'video':'image';showMedia(CFG.bgUrl,uk,'URL cargada');}else{openDB(function(db){if(!db)return;try{var tx=db.transaction('m','readonly');var rq=tx.objectStore('m').get('bg');rq.onsuccess=function(){var r=rq.result;if(r&&r.blob){showMedia(URL.createObjectURL(r.blob),r.kind,(r.kind==='video'?'Video: ':'Imagen: ')+(r.name||'guardado'));applyTheme();}};}catch(_){}});}}var activeTab=0;try{activeTab=parseInt(localStorage.getItem('yex_min_tab')||'0',10)||0;}catch(_){}if(activeTab<0||activeTab>=5)activeTab=0;var setTab=function(idx){activeTab=idx;try{localStorage.setItem('yex_min_tab',String(idx));}catch(_){}panes.forEach(function(p,i){p.classList.toggle('on',i===idx);});sideBar.querySelectorAll('.ym-tab').forEach(function(b,i){b.classList.toggle('on',i===idx);});scroll.scrollTop=0;};sideBar.querySelectorAll('.ym-tab').forEach(function(b){b.onclick=function(){setTab(parseInt(b.dataset.ti,10));};});var syncVst=function(){VSTS.forEach(function(v){var w=document.getElementById(v.id);var on=!!(w&&w.classList.contains('on'));var vc=vgrid.querySelector('[data-vst="'+v.id+'"]');if(vc)vc.classList.toggle('on',on);});};setTimeout(syncVst,200);var srchBtn=hdr.querySelector('\x23ym-a-srch'),qIn=srchBar.querySelector('\x23ym-q'),qX=srchBar.querySelector('\x23ym-qx');var doSearch=function(){var q=(qIn.value||'').trim().toLowerCase();qX.style.display=q?'block':'none';if(!q){panes.forEach(function(p,i){p.classList.toggle('on',i===activeTab);[].slice.call(p.children).forEach(function(c){c.style.display='';});});return;}panes.forEach(function(p,idx){if(idx===4){p.classList.remove('on');return;}p.classList.add('on');[].slice.call(p.children).forEach(function(c){if(c.classList&&(c.classList.contains('ym-grp')||c.classList.contains('ym-g2'))){c.style.display='none';return;}var txt=(c.textContent||'').toLowerCase();var inp=c.querySelector&&c.querySelector('[id]');var idt=inp?(inp.id||'').toLowerCase():'';c.style.display=(txt.indexOf(q)!==-1||idt.indexOf(q)!==-1)?'':'none';});});};srchBtn.onclick=function(){var on=srchBar.classList.toggle('on');srchBtn.classList.toggle('act',on);if(on)setTimeout(function(){qIn.focus();},40);else{qIn.value='';doSearch();}};qIn.addEventListener('input',doSearch);qX.onclick=function(){qIn.value='';doSearch();};var syncPD=function(){var po=!!window.__yexPrioActive,df=!!window.__fakeDeafActive;['\x23ym-a-prio','\x23ym-p-prio'].forEach(function(s){var e=root.querySelector(s);if(e)e.classList.toggle('on-g',po);});['\x23ym-a-deaf','\x23ym-p-deaf'].forEach(function(s){var e=root.querySelector(s);if(e)e.classList.toggle('on-r',df);});};var trigP=function(){var b=document.getElementById('yex-prio-btn');if(b)b.click();setTimeout(syncPD,20);};var trigD=function(){var b=document.getElementById('yex-deaf-btn');if(b)b.click();setTimeout(syncPD,20);};root.querySelector('\x23ym-a-prio').onclick=trigP;root.querySelector('\x23ym-p-prio').onclick=trigP;root.querySelector('\x23ym-a-deaf').onclick=trigD;root.querySelector('\x23ym-p-deaf').onclick=trigD;var pb=document.getElementById('yex-prio-btn'),db=document.getElementById('yex-deaf-btn');if(pb){pb.classList.add('ym-hide');pb.addEventListener('click',function(){setTimeout(syncPD,20);});}if(db){db.classList.add('ym-hide');db.addEventListener('click',function(){setTimeout(syncPD,20);});}var showPills=root.querySelector('\x23ymShowPills');if(showPills){showPills.onchange=function(){var s=showPills.checked;if(pb)pb.classList.toggle('ym-hide',!s);if(db)db.classList.toggle('ym-hide',!s);};}var setMin=function(m){root.classList.toggle('ym-min',!!m);if(m)root.classList.remove('ym-max');try{localStorage.setItem('yex_min_col',m?'1':'0');}catch(_){}setTimeout(fitBgMedia,260);};root.querySelector('\x23ym-a-min').onclick=function(){setMin(true);};root.querySelector('\x23ym-p-exp').onclick=function(){setMin(false);};var pop=hdr.querySelector('\x23ym-pop');hdr.querySelector('\x23ym-a-more').onclick=function(e){e.stopPropagation();pop.classList.toggle('on');};document.addEventListener('click',function(){pop.classList.remove('on');});hdr.querySelector('\x23ym-m-ss').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnForceStereo');if(b)b.click();};hdr.querySelector('\x23ym-m-max').onclick=function(){pop.classList.remove('on');root.classList.toggle('ym-max');setTimeout(fitBgMedia,260);};hdr.querySelector('\x23ym-m-dbg').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnDebug');if(b)b.click();};hdr.querySelector('\x23ym-m-rst').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnResetAll');if(b)b.click();};hdr.querySelector('\x23ym-m-kill').onclick=function(){pop.classList.remove('on');var b=document.getElementById('btnKillSwitch');if(b)b.click();};var bindDrag=function(handle){var down=false,moved=false,sx=0,sy=0,ox=0,oy=0;var stD=function(e){if(e.target&&e.target.closest&&e.target.closest('button'))return;down=true;moved=false;var ev=e.touches?e.touches[0]:e;var r=root.getBoundingClientRect();sx=ev.clientX;sy=ev.clientY;ox=r.left-ev.clientX;oy=r.top-ev.clientY;};var mvD=function(e){if(!down)return;var ev=e.touches?e.touches[0]:e;if(Math.abs(ev.clientX-sx)>5||Math.abs(ev.clientY-sy)>5)moved=true;if(!moved)return;if(e.cancelable)e.preventDefault();var nl=Math.max(4,Math.min(window.innerWidth-60,ev.clientX+ox));var nt=Math.max(4,Math.min(window.innerHeight-42,ev.clientY+oy));root.style.left=nl+'px';root.style.top=nt+'px';root.style.right='auto';root.style.bottom='auto';};var enD=function(){down=false;};handle.addEventListener('mousedown',stD);handle.addEventListener('touchstart',stD,{passive:true});document.addEventListener('mousemove',mvD);document.addEventListener('touchmove',mvD,{passive:false});document.addEventListener('mouseup',enD);document.addEventListener('touchend',enD);};bindDrag(hdr);bindDrag(pill);if(window.MutationObserver){var pDot=root.querySelector('\x23ym-pdot');if(led){new MutationObserver(function(){if(pDot)pDot.style.background=led.style.background||'rgb(233,179,43)';}).observe(led,{attributes:true,attributeFilter:['style']});}}syncStyleInputs();applyTheme();setTab(activeTab);try{if(localStorage.getItem('yex_min_col')==='1')setMin(true);}catch(_){}})();}catch(e){yexErr('minv6',e);}try{(function __yexRadarUI(){if(window.__yexRadarInit)return;var root=document.getElementById('yex-root');if(!root)return;var scroll=root.querySelector('.yx-scroll');var navHost=root.querySelector('.ym-side')||root.querySelector('.ym-tabs');if(!scroll||!navHost)return;window.__yexRadarInit=true;var oc=document.getElementById('yex-radar-css');if(oc)oc.remove();var st=document.createElement('style');st.id='yex-radar-css';st.textContent=['.yr-wrap{display:flex;flex-direction:column;gap:7px;}','.yr-box{position:relative;border-radius:14px;overflow:hidden;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);background:rgba(var(--ym-base-rgb,10,12,18),0.64);box-shadow:inset 0 1px 0 rgba(255,255,255,0.08);}','.yr-cvs{display:block;width:100\x25;height:184px;}','.yr-hud{position:absolute;top:7px;left:8px;right:8px;display:flex;align-items:center;justify-content:space-between;pointer-events:none;font-size:9px;font-weight:700;letter-spacing:0.6px;}','.yr-leg{display:flex;align-items:center;gap:7px;background:rgba(0,0,0,0.46);padding:3px 7px;border-radius:99px;border:1px solid rgba(255,255,255,0.09);}','.yr-leg span{display:flex;align-items:center;gap:4px;}','.yr-dot{width:6px;height:6px;border-radius:50\x25;display:inline-block;}','.yr-hbtns{display:flex;gap:4px;pointer-events:auto;}','.yr-hbtn{background:rgba(0,0,0,0.48);color:var(--ym-txt,white);border:1px solid rgba(255,255,255,0.14);border-radius:99px;padding:3px 7px;font-size:8.5px;font-weight:700;cursor:pointer;letter-spacing:0.4px;}','.yr-hbtn.on{background:rgba(var(--ym-acc-rgb,230,236,248),0.22);border-color:rgba(var(--ym-acc-rgb,230,236,248),0.50);color:var(--ym-acc,white);}','.yr-vs{border-radius:11px;padding:7px 9px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);display:flex;flex-direction:column;gap:5px;}','.yr-vstop{display:flex;align-items:center;justify-content:space-between;font-size:9px;font-weight:800;letter-spacing:0.6px;}','.yr-vsst{font-family:ui-monospace,SFMono-Regular,monospace;padding:1px 6px;border-radius:5px;font-size:9px;}','.yr-vsst.win{background:rgba(16,185,129,0.22);color:rgb(52,211,153);}','.yr-vsst.lose{background:rgba(244,63,94,0.22);color:rgb(251,113,133);}','.yr-vsst.tie{background:rgba(255,255,255,0.09);color:var(--ym-txt,white);opacity:0.75;}','.yr-vstrk{height:6px;border-radius:99px;background:rgba(255,255,255,0.09);overflow:hidden;display:flex;position:relative;}','.yr-vsme{height:100\x25;width:50\x25;background:linear-gradient(90deg,rgb(0,180,255),rgb(0,235,255));transition:width 0.1s linear;}','.yr-vsen{height:100\x25;flex:1;background:linear-gradient(90deg,rgb(255,62,108),rgb(220,24,72));}','.yr-vsmid{position:absolute;left:50\x25;top:0;bottom:0;width:1.5px;background:rgba(255,255,255,0.65);}','.yr-tele{display:grid;grid-template-columns:repeat(3,1fr);gap:5px;}','.yr-tcell{background:rgba(var(--ym-base-rgb,10,12,18),0.46);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.09);border-radius:9px;padding:5px 4px;text-align:center;}','.yr-tk{font-size:7.5px;opacity:0.52;font-weight:700;letter-spacing:0.6px;}','.yr-tv{font-size:9.5px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc,white);margin-top:2px;font-variant-numeric:tabular-nums;white-space:nowrap;}','.yr-ehdr{display:flex;align-items:center;justify-content:space-between;gap:6px;padding:2px 2px 0 2px;}','.yr-etit{font-size:9px;font-weight:800;letter-spacing:1.1px;color:var(--ym-txt,white);opacity:0.62;}','.yr-elock{background:rgba(var(--ym-card-rgb,255,255,255),0.08);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);color:var(--ym-txt,white);border-radius:99px;padding:2px 8px;font-size:8.5px;font-weight:700;cursor:pointer;}','.yr-elock.on{background:rgba(255,62,108,0.22);border-color:rgba(255,62,108,0.55);color:rgb(255,120,150);}','.yr-elist{display:flex;flex-direction:column;gap:5px;}','.yr-empty{border-radius:11px;padding:9px;text-align:center;font-size:9.5px;opacity:0.56;background:rgba(var(--ym-card-rgb,255,255,255),0.04);border:1px dashed rgba(var(--ym-bdr-rgb,255,255,255),0.12);}','.yr-erow{border-radius:11px;padding:7px 8px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-left:3px solid var(--yr-c,rgb(255,62,108));display:flex;flex-direction:column;gap:5px;cursor:pointer;transition:opacity 0.18s ease,border-color 0.15s ease;contain:layout style;}','.yr-erow.dim{opacity:0.46;}','.yr-erow.lk{border-color:var(--yr-c);box-shadow:0 0 12px rgba(255,255,255,0.08);}','.yr-erow-top{display:flex;align-items:center;justify-content:space-between;gap:5px;}','.yr-erow-id{display:flex;align-items:center;gap:5px;min-width:0;}','.yr-etag{font-size:9px;font-weight:800;padding:1px 5px;border-radius:5px;background:var(--yr-c);color:rgb(10,12,18);flex-shrink:0;}','.yr-ename{font-size:9.5px;font-weight:700;color:var(--ym-txt,white);opacity:0.85;max-width:66px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;}','.yr-edir{font-size:10px;font-weight:800;color:var(--ym-txt,white);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}','.yr-emeta{display:flex;align-items:center;justify-content:space-between;gap:4px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;color:rgba(255,255,255,0.78);font-variant-numeric:tabular-nums;}','.yr-card{border-radius:12px;padding:8px 9px;background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-left:2.5px solid var(--yr-c,rgb(0,224,255));display:flex;flex-direction:column;gap:6px;contain:layout style;}','.yr-ctop{display:flex;align-items:center;justify-content:space-between;gap:5px;}','.yr-ctit{display:flex;align-items:center;gap:6px;min-width:0;}','.yr-cname{font-size:10px;font-weight:800;letter-spacing:0.9px;color:var(--yr-c);}','.yr-dir{font-size:10.5px;font-weight:700;color:var(--ym-txt,white);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;}','.yr-bdgs{display:flex;align-items:center;gap:4px;flex-shrink:0;}','.yr-bdg{font-size:8px;font-weight:800;padding:2px 5px;border-radius:6px;letter-spacing:0.4px;background:rgba(255,255,255,0.09);color:var(--ym-txt,white);border:1px solid rgba(255,255,255,0.12);white-space:nowrap;}','.yr-bdg.st{background:rgba(16,185,129,0.20);color:rgb(52,211,153);border-color:rgba(52,211,153,0.40);}','.yr-bdg.mn{background:rgba(245,158,11,0.20);color:rgb(251,191,36);border-color:rgba(251,191,36,0.40);}','.yr-bdg.ph{background:rgba(244,63,94,0.22);color:rgb(251,113,133);border-color:rgba(251,113,133,0.45);}','.yr-bdg.sl{opacity:0.50;}','.yr-bars{display:grid;grid-template-columns:1fr 1fr;gap:6px;}','.yr-brow{display:flex;align-items:center;gap:4px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;}','.yr-blbl{font-weight:800;opacity:0.65;width:9px;}','.yr-btrk{flex:1;height:4.5px;border-radius:99px;background:rgba(255,255,255,0.10);overflow:hidden;}','.yr-bfil{height:100\x25;width:0\x25;border-radius:99px;background:var(--yr-c);transition:width 0.06s linear;}','.yr-bdb{width:30px;text-align:right;opacity:0.80;font-variant-numeric:tabular-nums;}','.yr-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:4px;}','.yr-cell{background:rgba(var(--ym-base-rgb,10,12,18),0.40);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.08);border-radius:8px;padding:4px 3px;text-align:center;}','.yr-ck{font-size:7.5px;opacity:0.52;letter-spacing:0.6px;font-weight:700;}','.yr-cv{font-size:9.5px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-txt,white);margin-top:1px;font-variant-numeric:tabular-nums;white-space:nowrap;}','.yr-pbar{display:flex;align-items:center;gap:6px;font-size:8.5px;font-family:ui-monospace,SFMono-Regular,monospace;opacity:0.85;}','.yr-ptrk{flex:1;height:4px;border-radius:99px;background:rgba(255,255,255,0.10);position:relative;}','.yr-pmid{position:absolute;left:50\x25;top:-1px;bottom:-1px;width:1px;background:rgba(255,255,255,0.35);}','.yr-pdot{position:absolute;top:-2px;width:8px;height:8px;border-radius:50\x25;background:var(--yr-c);transform:translateX(-50\x25);left:50\x25;box-shadow:0 0 8px var(--yr-c);}','.yr-cban{border-radius:11px;padding:7px 9px;background:rgba(var(--ym-base-rgb,10,12,18),0.58);border:1px solid rgba(var(--ym-acc-rgb,230,236,248),0.26);display:flex;align-items:center;justify-content:space-between;gap:6px;}','.yr-cbt{font-size:9.5px;font-weight:700;color:var(--ym-txt,white);line-height:1.25;}','.yr-cbs{font-size:8.5px;font-weight:800;padding:2px 6px;border-radius:6px;background:rgba(var(--ym-acc-rgb,230,236,248),0.18);color:var(--ym-acc,white);white-space:nowrap;flex-shrink:0;}','.yr-ctop2{display:grid;grid-template-columns:1fr 1.6fr;gap:5px;}','.yr-cgrid{display:grid;grid-template-columns:repeat(3,1fr);gap:5px;}','.yr-cbtn{background:rgba(var(--ym-card-rgb,255,255,255),calc(var(--ym-card-op,0.06) + 0.02));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.11);color:var(--ym-txt,white);border-radius:10px;padding:7px 4px;font-size:9.5px;font-weight:700;cursor:pointer;transition:all 0.15s ease;text-align:center;}','.yr-cbtn.on{background:rgba(var(--ym-acc-rgb,230,236,248),0.20);border-color:rgba(var(--ym-acc-rgb,230,236,248),0.55);color:var(--ym-acc,white);box-shadow:0 0 12px rgba(var(--ym-acc-rgb,230,236,248),0.22);}','.yr-cbtn.ai.on{background:rgba(16,185,129,0.22);border-color:rgba(52,211,153,0.58);color:rgb(52,211,153);}','.yr-cbtn.chase.on{background:rgba(0,224,255,0.22);border-color:rgba(0,224,255,0.62);color:rgb(0,224,255);box-shadow:0 0 12px rgba(0,224,255,0.25);}','.yr-log{border-radius:10px;padding:6px 8px;background:rgba(var(--ym-base-rgb,10,12,18),0.52);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.08);font-family:ui-monospace,SFMono-Regular,monospace;font-size:8.5px;line-height:1.45;color:rgba(255,255,255,0.72);max-height:78px;overflow-y:auto;}','.yr-log b{color:var(--ym-acc,white);}','.yr-pcnt{display:none;font-size:8.5px;font-weight:800;letter-spacing:0.4px;padding:2px 6px;border-radius:99px;background:rgba(16,185,129,0.22);color:rgb(52,211,153);border:1px solid rgba(52,211,153,0.45);white-space:nowrap;flex-shrink:0;}','\x23yex-root.ym-min.yr-pw{width:276px!important;}','.yr-hint{font-size:9px;opacity:0.56;text-align:center;line-height:1.35;padding:0 4px;}'].join('\n');document.head.appendChild(st);var isSide=navHost.classList.contains('ym-side');if(!isSide)navHost.style.gridTemplateColumns='repeat(6,1fr)';var rTab=document.createElement('button');rTab.className='ym-tab';rTab.id='ym-radar-tab';rTab.innerHTML=(isSide?'<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="4"/><line x1="12" y1="3" x2="12" y2="12"/><line x1="12" y1="12" x2="18.3" y2="8.5"/></svg>':'')+'<span>Radar</span>';var rPane=document.createElement('div');rPane.className='ym-pane';rPane.id='ym-radar-pane';var pill=root.querySelector('.ym-pill');var pillCnt=document.getElementById('ym-pcnt');if(!pillCnt&&pill){pillCnt=document.createElement('span');pillCnt.id='ym-pcnt';pillCnt.className='yr-pcnt';var pbHost=pill.querySelector('.ym-pbtns');if(pbHost)pill.insertBefore(pillCnt,pbHost);else pill.appendChild(pillCnt);}var mkMeCard=function(){return '<div class="yr-card" style="--yr-c:rgb(0,224,255);"><div class="yr-ctop"><div class="yr-ctit"><span class="yr-cname">YO</span><span class="yr-dir" id="yr-me-dir">SILENCIO</span></div><div class="yr-bdgs"><span class="yr-bdg sl" id="yr-me-mode">SILENCIO</span><span class="yr-bdg sl" id="yr-me-sdp">RED</span></div></div><div class="yr-bars"><div class="yr-brow"><span class="yr-blbl">L</span><div class="yr-btrk"><div class="yr-bfil" id="yr-me-bL"></div></div><span class="yr-bdb" id="yr-me-dL">-inf</span></div><div class="yr-brow"><span class="yr-blbl">R</span><div class="yr-btrk"><div class="yr-bfil" id="yr-me-bR"></div></div><span class="yr-bdb" id="yr-me-dR">-inf</span></div></div><div class="yr-grid"><div class="yr-cell"><div class="yr-ck">PAN</div><div class="yr-cv" id="yr-me-pan">C 0\x25</div></div><div class="yr-cell"><div class="yr-ck">HAAS</div><div class="yr-cv" id="yr-me-haas">0.0ms</div></div><div class="yr-cell"><div class="yr-ck">ANCHO</div><div class="yr-cv" id="yr-me-wid">0\x25</div></div><div class="yr-cell"><div class="yr-ck">FASE</div><div class="yr-cv" id="yr-me-cor">+0.00</div></div></div><div class="yr-pbar"><span>-1</span><div class="yr-ptrk"><div class="yr-pmid"></div><div class="yr-pdot" id="yr-me-pdot"></div></div><span>+1</span><span id="yr-me-ax" style="margin-left:4px;font-weight:700;">EJE: CENTRO</span></div></div>';};var aoOn=(typeof P!=='undefined'&&P.antiOvertalk!==undefined)?!!P.antiOvertalk:false;var aoDrv=(typeof P!=='undefined'&&P.aoDrive!==undefined)?P.aoDrive:18;var aoDen=(typeof P!=='undefined'&&P.aoDensity!==undefined)?Math.round(P.aoDensity*100):75;var aoCut=(typeof P!=='undefined'&&P.aoCut!==undefined)?P.aoCut:6;var aoSide=(typeof P!=='undefined'&&P.aoSide!==undefined)?Math.round(P.aoSide*100):100;var aoClip=(typeof P!=='undefined'&&P.aoClipMode)?P.aoClipMode:'Hard';var aoAutoEq=(typeof P!=='undefined'&&P.aoAutoEq!==undefined)?!!P.aoAutoEq:true;var aoSpd=(typeof P!=='undefined'&&P.aoSpeed)?P.aoSpeed:'Normal';var aoAgg=(typeof P!=='undefined'&&P.aoAggro)?P.aoAggro:'Normal';var cMode=(typeof P!=='undefined'&&P.counterMode)?P.counterMode:'OFF';rPane.innerHTML='<div class="yr-wrap"><div class="yr-box"><canvas class="yr-cvs" id="yr-cvs"></canvas><div class="yr-hud"><div class="yr-leg"><span><i class="yr-dot" style="background:rgb(255,62,108);box-shadow:0 0 6px rgb(255,62,108);"></i><b id="yr-ecnt">0 ENEMIGOS</b></span><span><i class="yr-dot" style="background:rgb(0,224,255);box-shadow:0 0 6px rgb(0,224,255);"></i>YO</span></div><div class="yr-hbtns"><button class="yr-hbtn on" id="yr-vec">CAMPO</button><button class="yr-hbtn" id="yr-clr">LIMPIAR</button></div></div></div><div class="yr-vs"><div class="yr-vstop"><span style="color:rgb(0,224,255);">YO</span><span class="yr-vsst tie" id="yr-vsst">ESPERANDO DUELO</span><span style="color:rgb(255,62,108);" id="yr-vs-en">ENEMIGO</span></div><div class="yr-vstrk"><div class="yr-vsme" id="yr-vsme"></div><div class="yr-vsen"></div><div class="yr-vsmid"></div></div></div><div class="yr-tele"><div class="yr-tcell"><div class="yr-tk">WEBRTC SALIDA</div><div class="yr-tv" id="yr-t-net">-- kbps</div></div><div class="yr-tcell"><div class="yr-tk">CLIPPER GR</div><div class="yr-tv" id="yr-t-gr">0.0 dB</div></div><div class="yr-tcell"><div class="yr-tk">EQ DINAMICO</div><div class="yr-tv" id="yr-t-eq">3.0 kHz</div></div></div><div class="yr-ehdr"><span class="yr-etit" id="yr-etit">ENEMIGOS EN VIVO (0)</span><button class="yr-elock" id="yr-elock">OBJ: AUTO</button></div><div class="yr-elist" id="yr-elist"><div class="yr-empty" id="yr-empty">Esperando enemigos hablando... (toca uno para fijar objetivo)</div></div>'+mkMeCard()+'<div class="ym-grp" style="margin-top:4px;">Counter Tactico APEX</div><div class="yr-cban"><div class="yr-cbt" id="yr-cinfo">Manual \u2022 Selecciona un counter o activa AUTO IA</div><span class="yr-cbs" id="yr-cst">OFF</span></div><div class="yr-ctop2"><button class="yr-cbtn" data-cm="OFF">OFF</button><button class="yr-cbtn ai" data-cm="AUTO">AUTO IA APEX</button></div><div class="yr-cgrid"><button class="yr-cbtn" data-cm="INHEAD">IN-HEAD</button><button class="yr-cbtn" data-cm="WIDE">WIDE</button><button class="yr-cbtn" data-cm="CENTRO">CENTRO</button><button class="yr-cbtn" data-cm="IZQ">IZQ</button><button class="yr-cbtn" data-cm="DER">DER</button><button class="yr-cbtn" data-cm="EVADIR">EVADIR</button></div><button class="yr-cbtn chase" data-cm="PERSEGUIR" style="width:100%;">AUTO PERSEGUIR (Seguir Enemigo)</button><div class="yx-row"><div class="yx-lbl">Reaccion IA</div><select id="yr-aoSpd" class="yx-sel"><option value="Rapida">Rapida (350ms)</option><option value="Normal">Normal (750ms)</option><option value="Estable">Estable (1200ms)</option></select></div><div class="yx-row"><div class="yx-lbl">Intensidad Counter</div><select id="yr-aoAgg" class="yx-sel"><option value="Normal">Normal (Limpio)</option><option value="Extrema">Extrema (PC Killer)</option></select></div><div class="yr-log" id="yr-log">Historial tactico listo...</div><div class="ym-grp" style="margin-top:4px;">Anti-Overtalk APEX (Stereo-Linked)</div><div class="yx-chk-row"><input type="checkbox" id="yr-aoOn"'+(aoOn?' checked':'')+'><label for="yr-aoOn">Maximizer Stereo-Linked</label></div><div class="yx-chk-row"><input type="checkbox" id="yr-aoAutoEq"'+(aoAutoEq?' checked':'')+'><label for="yr-aoAutoEq">EQ Dinamico Anti-Enemigo (Hueco FFT)</label></div><div class="yx-row"><div class="yx-lbl">Curva Clipper</div><select id="yr-aoClip" class="yx-sel"><option value="Hard">Hard (Brickwall PC)</option><option value="Aggro">Aggro (Presion Max)</option><option value="Soft">Soft (Calido)</option></select></div><div class="yx-row"><div class="yx-val" id="yr-v-drv">'+aoDrv+' dB</div><input type="range" id="yr-aoDrv" min="0" max="40" step="1" value="'+aoDrv+'"><div class="yx-lbl">Empuje RMS (Drive)</div></div><div class="yx-row"><div class="yx-val" id="yr-v-den">'+aoDen+'\x25</div><input type="range" id="yr-aoDen" min="0" max="100" step="5" value="'+aoDen+'"><div class="yx-lbl">Densidad Vocal (OTT)</div></div><div class="yx-row"><div class="yx-val" id="yr-v-cut">+'+aoCut+' dB</div><input type="range" id="yr-aoCut" min="0" max="12" step="0.5" value="'+aoCut+'"><div class="yx-lbl">Corte Vocal Presencia</div></div><div class="yx-row"><div class="yx-val" id="yr-v-side">'+aoSide+'\x25</div><input type="range" id="yr-aoSide" min="100" max="175" step="5" value="'+aoSide+'"><div class="yx-lbl">Side Boost (Anchura)</div></div><div class="yr-hint" id="yr-hint">Multi-Radar DSP 100\x25 real \u2022 Toca un enemigo para fijarlo.</div></div>';scroll.appendChild(rPane);rPane.querySelector('\x23yr-aoSpd').value=aoSpd;rPane.querySelector('\x23yr-aoAgg').value=aoAgg;rPane.querySelector('\x23yr-aoClip').value=aoClip;var origTabs=[].slice.call(navHost.querySelectorAll('.ym-tab'));origTabs.forEach(function(tb){tb.addEventListener('click',function(){rTab.classList.remove('on');rPane.classList.remove('on');});});rTab.onclick=function(){navHost.querySelectorAll('.ym-tab').forEach(function(b){b.classList.remove('on');});scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});rTab.classList.add('on');rPane.classList.add('on');scroll.scrollTop=0;startRadar();};navHost.appendChild(rTab);var qIn=root.querySelector('\x23ym-q');if(qIn){qIn.addEventListener('input',function(){var q=(qIn.value||'').trim();if(q){rPane.classList.remove('on');}else if(rTab.classList.contains('on')){scroll.querySelectorAll('.ym-pane').forEach(function(p){p.classList.remove('on');});rPane.classList.add('on');startRadar();}});}var EN_COLS=[['rgb(255,62,108)','rgba(255,62,108,0.22)'],['rgb(255,159,28)','rgba(255,159,28,0.22)'],['rgb(192,132,252)','rgba(192,132,252,0.22)'],['rgb(250,204,21)','rgba(250,204,21,0.22)'],['rgb(52,211,153)','rgba(52,211,153,0.22)'],['rgb(251,113,133)','rgba(251,113,133,0.22)']];var showVec=true,trMe=[],evLog=[],liveGR=0,curEqHz=3000,lockedId='',nameCache={},nameTryT={},enStates={},enRows={};var bVec=rPane.querySelector('\x23yr-vec'),bClr=rPane.querySelector('\x23yr-clr'),logBox=rPane.querySelector('\x23yr-log'),eListEl=rPane.querySelector('\x23yr-elist'),eEmptyEl=rPane.querySelector('\x23yr-empty'),eTitEl=rPane.querySelector('\x23yr-etit'),eLockBtn=rPane.querySelector('\x23yr-elock'),eCntEl=rPane.querySelector('\x23yr-ecnt'),vsEnEl=rPane.querySelector('\x23yr-vs-en');bVec.onclick=function(){showVec=!showVec;bVec.classList.toggle('on',showVec);};bClr.onclick=function(){trMe.length=0;Object.keys(enStates).forEach(function(k){enStates[k].tr.length=0;});evLog.length=0;logBox.textContent='Historial limpiado.';};eLockBtn.onclick=function(){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');};var hookVoiceSsrc=function(){var ws=window.__yexVoiceWS;if(!ws||ws.__yexSsrcHooked)return;ws.__yexSsrcHooked=true;window.__yexSsrcMap=window.__yexSsrcMap||{};ws.addEventListener('message',function(ev){if(typeof ev.data!=='string'||ev.data.charAt(0)!=='{')return;try{var m=JSON.parse(ev.data);if(m&&m.d&&m.d.user_id){if(m.op===5&&m.d.ssrc)window.__yexSsrcMap[m.d.ssrc]=String(m.d.user_id);else if(m.op===12&&m.d.audio_ssrc)window.__yexSsrcMap[m.d.audio_ssrc]=String(m.d.user_id);}}catch(_){}});};var resolveName=function(tk){if(tk.name)return tk.name;if(!tk.uid&&tk.receiver&&tk.receiver.getSynchronizationSources){try{var srcs=tk.receiver.getSynchronizationSources();if(srcs&&srcs.length&&window.__yexSsrcMap){var u=window.__yexSsrcMap[srcs[0].source];if(u)tk.uid=u;}}catch(_){}}if(!tk.uid)return '';if(nameCache[tk.uid]){tk.name=nameCache[tk.uid];return tk.name;}var now=performance.now();if(now-(nameTryT[tk.uid]||0)<4000)return '';nameTryT[tk.uid]=now;try{var img=document.querySelector('img[src*="/avatars/'+tk.uid+'/"]');if(img){var p=img.parentElement;for(var up=0;up<4&&p;up++){var sp=p.querySelector('span[class*="username"],div[class*="username"],span[class*="name"],div[class*="name"]');if(sp&&sp.textContent&&sp.textContent.trim()){var nm=sp.textContent.trim().slice(0,12);nameCache[tk.uid]=nm;tk.name=nm;return nm;}p=p.parentElement;}}}catch(_){}return '';};var pushLog=function(tag,msg){var d=new Date();var ts=('0'+d.getHours()).slice(-2)+':'+('0'+d.getMinutes()).slice(-2)+':'+('0'+d.getSeconds()).slice(-2);evLog.unshift('<div>'+ts+' <b>['+tag+']</b> '+msg+'</div>');if(evLog.length>6)evLog.pop();logBox.innerHTML=evLog.join('');};var updPill=function(txt,active){if(!pillCnt)return;if(!active){pillCnt.style.display='none';root.classList.remove('yr-pw');}else{pillCnt.style.display='inline-block';pillCnt.textContent=txt;root.classList.add('yr-pw');}};var extraCut=0,extraSide=0;var boostSenders=function(){var _nb=performance.now();if(_nb-(window.__yexLastBst||0)<3000)return;window.__yexLastBst=_nb;if(typeof NET==='undefined'||!NET.pcs)return;NET.pcs.forEach(function(pc){try{if(!pc||pc.connectionState==='closed')return;pc.getSenders().forEach(function(sn){if(!sn||!sn.track||sn.track.kind!=='audio'||!sn.getParameters||!sn.setParameters)return;var pr=sn.getParameters();if(!pr||!pr.encodings||!pr.encodings.length)return;var enc=pr.encodings[0],br=Math.max(384000,(typeof P!=='undefined'&&P.bitrate)?P.bitrate:384000),chg=false;if(enc.maxBitrate!==br){enc.maxBitrate=br;chg=true;}if(enc.priority!=='high'){enc.priority='high';chg=true;}if(enc.networkPriority!=='high'){enc.networkPriority='high';chg=true;}if(chg)sn.setParameters(pr).catch(function(){});});}catch(_){}});};var bindGR=function(){if(typeof C==='undefined'||!C.stereoMaxNode||!C.stereoMaxNode.port||C.stereoMaxNode.__yrGR)return;C.stereoMaxNode.__yrGR=true;C.stereoMaxNode.port.onmessage=function(e){if(e.data&&e.data.gr!==undefined)liveGR=e.data.gr;};};var syncAO=function(){if(typeof P==='undefined'||typeof C==='undefined')return;bindGR();var ctx=C.engineCtx;var on=P.antiOvertalk!==undefined?!!P.antiOvertalk:false;var drv=P.aoDrive!==undefined?P.aoDrive:18;var den=P.aoDensity!==undefined?P.aoDensity:0.75;var cut=P.aoCut!==undefined?P.aoCut:6;var clip=P.aoClipMode||'Hard';var side=window.__yexPnpSolo?1.0:Math.min(1.8,(P.aoSide!==undefined?P.aoSide:1.0)+extraSide);var ps=window.__yexPowerState;if(C.stereoMaxNode&&C.stereoMaxNode.port){try{var msg={on:on,driveDb:drv,density:den,ceil:0.994,clipMode:clip,sideBoost:side,powerBoostDb:0};C.stereoMaxNode.port.postMessage(msg);}catch(_){}}if(ctx){var t0=ctx.currentTime;if(C.masterLimiter){C.masterLimiter.ratio.value=20;C.masterLimiter.threshold.value=-1;C.masterLimiter.knee.value=0;C.masterLimiter.attack.value=0.001;C.masterLimiter.release.value=0.05;}if(C.antiCutHP)C.antiCutHP.frequency.setTargetAtTime(on?145:20,t0,0.02);if(C.antiCutPres){C.antiCutPres.frequency.setTargetAtTime(curEqHz,t0,0.05);C.antiCutPres.gain.setTargetAtTime(on?Math.min(14,cut+extraCut):0,t0,0.02);}if(C.antiCutAir)C.antiCutAir.gain.setTargetAtTime(on?Math.min(7,cut*0.45):0,t0,0.02);}if(on)boostSenders();};window.__yexSyncAO=syncAO;var callSyncAO=function(){if(window.__yexSyncAO)window.__yexSyncAO();else syncAO();};var setSlBar=function(el){if(el)el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');};var cAoOn=rPane.querySelector('\x23yr-aoOn'),cAoEq=rPane.querySelector('\x23yr-aoAutoEq'),selClip=rPane.querySelector('\x23yr-aoClip'),selSpd=rPane.querySelector('\x23yr-aoSpd'),selAgg=rPane.querySelector('\x23yr-aoAgg'),sDrv=rPane.querySelector('\x23yr-aoDrv'),sDen=rPane.querySelector('\x23yr-aoDen'),sCut=rPane.querySelector('\x23yr-aoCut'),sSide=rPane.querySelector('\x23yr-aoSide');[sDrv,sDen,sCut,sSide].forEach(setSlBar);cAoOn.onchange=function(){if(typeof P==='undefined')return;P.antiOvertalk=cAoOn.checked;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};cAoEq.onchange=function(){if(typeof P==='undefined')return;P.aoAutoEq=cAoEq.checked;if(!P.aoAutoEq)curEqHz=3000;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};selClip.onchange=function(){if(typeof P==='undefined')return;P.aoClipMode=selClip.value;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();};selSpd.onchange=function(){if(typeof P==='undefined')return;P.aoSpeed=selSpd.value;if(typeof C!=='undefined')C.scheduleSave();};selAgg.onchange=function(){if(typeof P==='undefined')return;P.aoAggro=selAgg.value;if(window.__yexCounterActiveStance&&window.__yexCounterActiveStance!=='OFF')applyStance(window.__yexCounterActiveStance);if(typeof C!=='undefined')C.scheduleSave();};sDrv.oninput=function(){var v=parseFloat(sDrv.value);rPane.querySelector('\x23yr-v-drv').textContent=v+' dB';setSlBar(sDrv);if(typeof P!=='undefined'){P.aoDrive=v;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sDen.oninput=function(){var v=parseFloat(sDen.value);rPane.querySelector('\x23yr-v-den').textContent=v+'\x25';setSlBar(sDen);if(typeof P!=='undefined'){P.aoDensity=v/100;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sCut.oninput=function(){var v=parseFloat(sCut.value);rPane.querySelector('\x23yr-v-cut').textContent='+'+v+' dB';setSlBar(sCut);if(typeof P!=='undefined'){P.aoCut=v;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};sSide.oninput=function(){var v=parseFloat(sSide.value);rPane.querySelector('\x23yr-v-side').textContent=v+'\x25';setSlBar(sSide);if(typeof P!=='undefined'){P.aoSide=v/100;callSyncAO();if(typeof C!=='undefined')C.scheduleSave();}};var applyStance=function(stName){var prev=window.__yexCounterActiveStance||'OFF';window.__yexCounterActiveStance=stName||'OFF';var b=window.BienNodes,ctx=typeof C!=='undefined'?C.engineCtx:null;if(!b||!ctx)return;var t0=ctx.currentTime,tc=0.02;var sp=function(pr,v){if(!pr)return;if(pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc);else pr.value=v;};if(!stName||stName==='OFF'){extraCut=0;extraSide=0;callSyncAO();return;}if(stName==='PERSEGUIR')return;var ex=(typeof P!=='undefined'&&P.aoAggro==='Extrema');if(b.mic3DInput&&b.mic3DBypass){sp(b.mic3DInput.gain,0);sp(b.mic3DBypass.gain,1);}if(b.outRouter){b.outRouter.gLL.gain.value=1;b.outRouter.gLR.gain.value=0;b.outRouter.gRL.gain.value=0;b.outRouter.gRR.gain.value=1;}if(window.PaniNodes&&window.PaniNodes.router){var prt=window.PaniNodes.router;prt.gLL.gain.value=1;prt.gLR.gain.value=0;prt.gRL.gain.value=0;prt.gRR.gain.value=1;}var fx=b.micStereoFX,pol=window.PaniNodes&&window.PaniNodes.polarityNode;if(stName==='INHEAD'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,ex?0.018:0.015);sp(fx.wideL&&fx.wideL.gain,ex?0.85:0.68);sp(fx.wideR&&fx.wideR.gain,ex?-0.85:-0.68);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,ex?0.0052:0.0040);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,0);sp(fx.qhWetL&&fx.qhWetL.gain,1);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:-1,gR:1});extraCut=ex?2.5:1.5;extraSide=ex?0.25:0.12;}else if(stName==='WIDE'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.019);sp(fx.wideL&&fx.wideL.gain,ex?0.92:0.76);sp(fx.wideR&&fx.wideR.gain,ex?-0.92:-0.76);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,ex?0.0068:0.0055);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,0);sp(fx.qhWetR&&fx.qhWetR.gain,1);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.0:1.0;extraSide=ex?0.35:0.20;}else if(stName==='CENTRO'){sp(b.micPan&&b.micPan.pan,0);sp(b.inHeadBase&&b.inHeadBase.offset,0);if(fx){sp(fx.wideL&&fx.wideL.gain,0);sp(fx.wideR&&fx.wideR.gain,0);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?4.5:3.0;extraSide=0;}else if(stName==='IZQ'){sp(b.micPan&&b.micPan.pan,ex?-0.98:-0.90);sp(b.inHeadBase&&b.inHeadBase.offset,ex?-0.85:-0.70);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.005);sp(fx.wideL&&fx.wideL.gain,0.12);sp(fx.wideR&&fx.wideR.gain,-0.12);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.5:1.5;extraSide=0;}else if(stName==='DER'){sp(b.micPan&&b.micPan.pan,ex?0.98:0.90);sp(b.inHeadBase&&b.inHeadBase.offset,ex?0.85:0.70);if(fx){sp(fx.sDecorr&&fx.sDecorr.delayTime,0.005);sp(fx.wideL&&fx.wideL.gain,0.12);sp(fx.wideR&&fx.wideR.gain,-0.12);sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}if(pol&&pol.port)pol.port.postMessage({gL:1,gR:1});extraCut=ex?2.5:1.5;extraSide=0;}callSyncAO();if(prev!==stName&&cMode!=='AUTO'&&cMode!=='EVADIR')pushLog(stName,'Activado manual');};window.__yexApplyCounter=applyStance;if(!window.__yexReapplyWrapped&&typeof window.__yexReapply==='function'){window.__yexReapplyWrapped=true;var _origRe=window.__yexReapply;window.__yexReapply=function(){_origRe();if(window.__yexCounterActiveStance&&window.__yexCounterActiveStance!=='OFF')applyStance(window.__yexCounterActiveStance);};}var cInfo=rPane.querySelector('\x23yr-cinfo'),cSt=rPane.querySelector('\x23yr-cst');var curAutoSt='INHEAD',candAutoSt='INHEAD',candAutoN=0,lastSwitchT=0,panHist=[];var setCounterMode=function(m,silent){cMode=m;if(typeof P!=='undefined'){P.counterMode=m;if(typeof C!=='undefined')C.scheduleSave();}rPane.querySelectorAll('.yr-cbtn').forEach(function(bt){bt.classList.toggle('on',bt.dataset.cm===m);});if(m==='OFF'){window.__yexCounterActiveStance='OFF';extraCut=0;extraSide=0;cSt.textContent='OFF';cInfo.textContent='Manual \u2022 Controles normales activos';updPill('',false);if(!silent){if(typeof C!=='undefined')C.update();if(typeof window.__yexReapply==='function')window.__yexReapply();}}else if(m==='AUTO'){cSt.textContent='AI: '+curAutoSt;cInfo.textContent='AUTO IA APEX \u2022 Escaneando enemigos...';updPill('AI:'+curAutoSt,true);pushLog('AUTO','IA APEX Multi-Enemigo activa');applyStance(curAutoSt);}else if(m==='EVADIR'){cSt.textContent='EVADIR';cInfo.textContent='Evasion activa \u2022 Buscando oido libre...';updPill('EVADIR',true);pushLog('EVADIR','Modo evasion de oido activo');applyStance(curAutoSt);}else if(m==='PERSEGUIR'){cSt.textContent='PERSEGUIR';cInfo.textContent='Auto Perseguir activo \u2022 Buscando enemigo...';updPill('PRS',true);pushLog('PERSEGUIR','Auto Perseguir activo');}else{cSt.textContent=m;var mapT={INHEAD:'In-Head \u2022 Polarity L + Haas + Wider',WIDE:'Wide \u2022 Estereo abierto sin invertir fase',CENTRO:'Centro Duro \u2022 Anti In-Head + Presencia',IZQ:'Izquierda Dura \u2022 Oido izquierdo',DER:'Derecha Dura \u2022 Oido derecho'};cInfo.textContent=mapT[m]||m;updPill(m,true);applyStance(m);}};window.__yexSetCounter=setCounterMode;rPane.querySelectorAll('.yr-cbtn').forEach(function(bt){bt.onclick=function(){setCounterMode(bt.dataset.cm);};});setTimeout(function(){setCounterMode(cMode);callSyncAO();},350);var evalAutoMulti=function(actList,foc){if(cMode==='PERSEGUIR'){if(!actList.length||!foc){cSt.textContent='PRS:WAIT';cInfo.textContent='Auto Perseguir \u2022 Esperando enemigo...';updPill('PRS:WAIT',true);return;}var b=window.BienNodes,ctx=typeof C!=='undefined'?C.engineCtx:null;if(!b||!ctx)return;var t0=ctx.currentTime,sp=function(pr,v,tc){if(!pr)return;if(pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc||0.015);else pr.value=v;};var ex=(typeof P!=='undefined'&&P.aoAggro==='Extrema');if(b.mic3DInput&&b.mic3DBypass){sp(b.mic3DInput.gain,0);sp(b.mic3DBypass.gain,1);}if(b.outRouter){b.outRouter.gLL.gain.value=1;b.outRouter.gLR.gain.value=0;b.outRouter.gRL.gain.value=0;b.outRouter.gRR.gain.value=1;}if(window.PaniNodes&&window.PaniNodes.router){var prt=window.PaniNodes.router;prt.gLL.gain.value=1;prt.gLR.gain.value=0;prt.gRL.gain.value=0;prt.gRR.gain.value=1;}var fx=b.micStereoFX,pol=window.PaniNodes&&window.PaniNodes.polarityNode;var px=Math.max(-1,Math.min(1,foc.panX*(ex?1.25:1.05)));var isInv=(foc.mode==='FASE INV'||foc.corr<-0.35),isHaas=(Math.abs(foc.haasMs)>=0.4),isWide=(foc.width>=30&&!isInv);sp(b.micPan&&b.micPan.pan,px,0.015);sp(b.inHeadBase&&b.inHeadBase.offset,px*(ex?0.85:0.6),0.015);if(fx){var wAmt=isInv?(ex?0.82:0.65):(isWide?Math.min(0.9,(foc.width/100)*(ex?1.05:0.85)):0);sp(fx.sDecorr&&fx.sDecorr.delayTime,isInv?0.016:0.014,0.02);sp(fx.wideL&&fx.wideL.gain,wAmt,0.02);sp(fx.wideR&&fx.wideR.gain,-wAmt,0.02);if(isHaas){var hSec=Math.min(0.012,Math.abs(foc.haasMs)/1000);if(foc.haasMs>0){sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,hSec);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,0);sp(fx.qhWetR&&fx.qhWetR.gain,1);}else{sp(fx.qhDelayL&&fx.qhDelayL.delayTime,hSec);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,0);sp(fx.qhWetL&&fx.qhWetL.gain,1);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}}else{sp(fx.qhDelayL&&fx.qhDelayL.delayTime,0);sp(fx.qhDelayR&&fx.qhDelayR.delayTime,0);sp(fx.qhDryL&&fx.qhDryL.gain,1);sp(fx.qhWetL&&fx.qhWetL.gain,0);sp(fx.qhDryR&&fx.qhDryR.gain,1);sp(fx.qhWetR&&fx.qhWetR.gain,0);}}if(pol&&pol.port)pol.port.postMessage(isInv?{gL:-1,gR:1}:{gL:1,gR:1});extraCut=ex?3.5:2.0;extraSide=isWide?(ex?0.25:0.15):0;callSyncAO();window.__yexCounterActiveStance='PERSEGUIR';var pPct=Math.round(Math.abs(px)*100),sLbl=pPct<8?'C':((px<0?'L':'R')+pPct+'%'),mLbl=isInv?'IN-HEAD':(isHaas?('HAAS '+sLbl):(isWide?('WIDE '+sLbl):sLbl));cSt.textContent='PRS:'+mLbl;cInfo.textContent='Persiguiendo '+foc.tag+(foc.name?' ('+foc.name+')':'')+' \u2192 '+mLbl;updPill('PRS:'+sLbl,true);return;}if(cMode!=='AUTO'&&cMode!=='EVADIR')return;if(!actList.length||!foc)return;var spd=(typeof P!=='undefined'&&P.aoSpeed)||'Normal';var needN=spd==='Rapida'?2:(spd==='Estable'?7:4);var waitMs=spd==='Rapida'?350:(spd==='Estable'?1200:750);var isMonoNet=(typeof NET!=='undefined'&&NET.status==='bad');var rec='INHEAD',why='';var multi=(!lockedId&&actList.length>=2);if(isMonoNet){rec='CENTRO';why='Seguro SDP MONO \u2192 Centro (sin cancelacion)';}else if(cMode==='EVADIR'){var nL=0,nR=0;for(var e0=0;e0<actList.length;e0++){if(actList[e0].panX<-0.12)nL++;else if(actList[e0].panX>0.12)nR++;}if(multi&&nL>0&&nR===0){rec='DER';why=actList.length+' enemigos a IZQ \u2192 Oido DER libre';}else if(multi&&nR>0&&nL===0){rec='IZQ';why=actList.length+' enemigos a DER \u2192 Oido IZQ libre';}else if(multi&&nL>0&&nR>0){rec='CENTRO';why=actList.length+' enemigos (IZQ+DER) \u2192 Centro';}else if(foc.panX<-0.10){rec='DER';why='Evadir '+foc.tag+' IZQ ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 DER';}else if(foc.panX>0.10){rec='IZQ';why='Evadir '+foc.tag+' DER ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 IZQ';}else{rec='INHEAD';why=foc.tag+' centro \u2192 Envolver In-Head';}}else if(multi){var cL=0,cR=0,cC=0;for(var e1=0;e1<actList.length;e1++){var ex=actList[e1];if(ex.mode==='SOLO IZQ'||ex.panX<-0.16)cL++;else if(ex.mode==='SOLO DER'||ex.panX>0.16)cR++;else cC++;}if(cL>0&&cR===0&&cC===0){rec='DER';why=actList.length+' enemigos IZQ \u2192 Oido DER libre';}else if(cR>0&&cL===0&&cC===0){rec='IZQ';why=actList.length+' enemigos DER \u2192 Oido IZQ libre';}else if(cL>0&&cR>0&&cC===0){rec='CENTRO';why=actList.length+' enemigos (IZQ+DER) \u2192 Cortar Centro';}else if(cL>0&&cR>0&&cC>0){rec='INHEAD';why=actList.length+' enemigos (caos) \u2192 Envolver In-Head';}else if(foc.mode==='SOLO IZQ'||foc.panX<-0.16){rec='DER';why=foc.tag+' (+'+(actList.length-1)+') IZQ \u2192 Oido DER';}else if(foc.mode==='SOLO DER'||foc.panX>0.16){rec='IZQ';why=foc.tag+' (+'+(actList.length-1)+') DER \u2192 Oido IZQ';}else if(foc.mode==='FASE INV'||foc.corr<-0.35){rec='CENTRO';why=foc.tag+' IN-HEAD \u2192 Cortar Centro';}else{rec='INHEAD';why=actList.length+' enemigos MONO \u2192 Envolver In-Head';}}else{var pf=lockedId?('['+foc.tag+'] '):(foc.tag+' ');panHist.push(foc.panX);if(panHist.length>14)panHist.shift();var isOsc=false;if(panHist.length>=10){var mn=1,mx=-1,trv=0;for(var h=0;h<panHist.length;h++){if(panHist[h]<mn)mn=panHist[h];if(panHist[h]>mx)mx=panHist[h];if(h>0)trv+=Math.abs(panHist[h]-panHist[h-1]);}if((mx-mn)>0.52&&trv>1.55)isOsc=true;}if(foc.mode==='SOLO IZQ'||foc.panX<-0.16){rec='DER';why=pf+'IZQ ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 DER libre';}else if(foc.mode==='SOLO DER'||foc.panX>0.16){rec='IZQ';why=pf+'DER ('+Math.round(Math.abs(foc.panX)*100)+'\x25) \u2192 IZQ libre';}else if(foc.mode==='FASE INV'||foc.corr<-0.35){rec='CENTRO';why=pf+'IN-HEAD \u2192 Cortar al Centro';}else if(isOsc){rec='INHEAD';why=pf+'rebotando \u2192 Ancla In-Head';}else if(Math.abs(foc.haasMs)>=0.75){if(foc.haasMs>0){rec='DER';why=pf+'Haas IZQ ('+foc.haasMs.toFixed(1)+'ms) \u2192 DER seco';}else{rec='IZQ';why=pf+'Haas DER ('+Math.abs(foc.haasMs).toFixed(1)+'ms) \u2192 IZQ seco';}}else if(foc.mode==='ESTEREO'&&foc.width>=38&&foc.corr<0.75){rec='CENTRO';why=pf+'Estereo abierto \u2192 Centro duro';}else{rec='INHEAD';why=pf+'MONO \u2192 Envolver In-Head';}}if(rec===candAutoSt)candAutoN++;else{candAutoSt=rec;candAutoN=1;}var now=performance.now();if(rec!==curAutoSt&&candAutoN>=needN&&(now-lastSwitchT)>waitMs){curAutoSt=rec;lastSwitchT=now;applyStance(curAutoSt);pushLog('AI:'+curAutoSt,why);}else if(window.__yexCounterActiveStance!==curAutoSt){applyStance(curAutoSt);}var tag=(cMode==='EVADIR'?'EV:':'AI:')+curAutoSt;cSt.textContent=tag;cInfo.textContent=why;updPill(tag,true);};var tmpL=new Float32Array(1024),tmpR=new Float32Array(1024),focL=new Float32Array(1024),focR=new Float32Array(1024),tmpFL=new Float32Array(512),tmpFR=new Float32Array(512);var runAutoEq=function(focTrack,focEn){var useEq=(typeof P==='undefined'||P.aoAutoEq!==false)&&(typeof P==='undefined'||P.antiOvertalk!==false);var tgtHz=3000;if(useEq&&focEn&&focEn.active&&focTrack&&focTrack.anL&&focTrack.anR){focTrack.anL.getFloatFrequencyData(tmpFL);focTrack.anR.getFloatFrequencyData(tmpFR);var sr=focTrack.ctx?focTrack.ctx.sampleRate:48000,bHz=sr/1024;var avgB=function(f0,f1){var i0=Math.max(1,Math.round(f0/bHz)),i1=Math.min(510,Math.round(f1/bHz)),s=0,n=0;for(var i=i0;i<=i1;i++){s+=0.5*(tmpFL[i]+tmpFR[i]);n++;}return n?s/n:-95;};var bLo=avgB(320,980)-4,bMd=avgB(980,2450)+2,bHi=avgB(2450,5200)+7;if(bHi>=bMd&&bHi>=bLo)tgtHz=1950;else if(bMd>=bLo)tgtHz=3650;else tgtHz=2850;}curEqHz+=0.18*(tgtHz-curEqHz);if(typeof C!=='undefined'&&C.antiCutPres&&C.engineCtx)C.antiCutPres.frequency.setTargetAtTime(curEqHz,C.engineCtx.currentTime,0.04);};var ensureSelfRig=function(){var bn=window.BienNodes;var ctx=window.DiscordContext||(typeof C!=='undefined'?C.engineCtx:null);if(!bn||!ctx)return null;var tap=bn._finalTap||bn._force2chNode||bn.finalGain;if(!tap)return null;var rg=window.__yexSelfRig;if(rg&&rg.tap===tap&&rg.ctx===ctx)return rg;if(rg){try{rg.tap.disconnect(rg.bus);}catch(_){}try{rg.bus.disconnect();rg.split.disconnect();}catch(_){}}try{var bus=ctx.createGain();bus.channelCount=2;bus.channelCountMode='explicit';bus.channelInterpretation='speakers';var split=ctx.createChannelSplitter(2);var anL=ctx.createAnalyser();var anR=ctx.createAnalyser();anL.fftSize=1024;anR.fftSize=1024;anL.smoothingTimeConstant=0.35;anR.smoothingTimeConstant=0.35;tap.connect(bus);bus.connect(split);split.connect(anL,0);split.connect(anR,1);rg={ctx:ctx,tap:tap,bus:bus,split:split,anL:anL,anR:anR};window.__yexSelfRig=rg;callSyncAO();return rg;}catch(_){return null;}};var mkState=function(ownBuf){return{tL:ownBuf?new Float32Array(1024):null,tR:ownBuf?new Float32Array(1024):null,smX:0,smY:0,smSRat:0,smCorr:1,smIld:0,smHaas:0,smDbL:-96,smDbR:-96,smDb:-96,curMode:'SILENCIO',curCls:'sl',candMode:'SILENCIO',candN:0,silN:9,haasN:0,lastDir:'SILENCIO',lastAx:'EJE: CENTRO',tr:[],lastAct:0,_ht:0,_lH:0};};var stMe=mkState(true);var analyzeOne=function(rig,stB,isSelf,noH,keepWave){var defAx=isSelf?'Y:CENTRO \u2022 Z:CENTRO':'2D (L/R)';var bL=stB.tL||tmpL,bR=stB.tR||tmpR;var out={active:false,dbL:-96,dbR:-96,db:-96,panX:0,y:0,haasMs:0,width:0,corr:0,mode:'SILENCIO',cls:'sl',dir:'SILENCIO',ax:defAx,tL:bL,tR:bR};if(!rig||!rig.anL||!rig.anR)return out;var sr=rig.ctx?rig.ctx.sampleRate:48000;rig.anL.getFloatTimeDomainData(bL);rig.anR.getFloatTimeDomainData(bR);var N=1024,sL=0,sR=0,sLR=0,sM=0,sS=0;for(var i=0;i<N;i+=2){var l=bL[i],r=bR[i];sL+=l*l;sR+=r*r;sLR+=l*r;var m=0.5*(l+r),d=0.5*(l-r);sM+=m*m;sS+=d*d;}var inv=1/512,rL=Math.sqrt(sL*inv),rR=Math.sqrt(sR*inv),rTot=Math.sqrt(0.5*(sL+sR)*inv);var dbL=rL>1e-6?20*Math.log10(rL):-96,dbR=rR>1e-6?20*Math.log10(rR):-96,db=rTot>1e-6?20*Math.log10(rTot):-96;if(db<=-50){stB.silN++;stB.smDbL=Math.max(-96,stB.smDbL-4);stB.smDbR=Math.max(-96,stB.smDbR-4);stB.smDb=Math.max(-96,stB.smDb-4);if(stB.silN>=7){stB.smX*=0.8;stB.smY*=0.8;stB.smSRat*=0.7;stB.smHaas*=0.5;stB.haasN=0;stB.curMode='SILENCIO';stB.curCls='sl';stB.candMode='SILENCIO';stB.candN=0;out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.dir=stB.lastDir;return out;}out.active=true;out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.y=stB.smY;out.haasMs=stB.haasN>=2?stB.smHaas:0;out.width=Math.min(100,Math.round(stB.smSRat*200));out.corr=stB.smCorr;out.mode=stB.curMode;out.cls=stB.curCls;out.dir=stB.lastDir;out.ax=stB.lastAx;return out;}stB.silN=0;stB.lastAct=performance.now();out.active=true;stB.smDbL=stB.smDbL<-88?dbL:(stB.smDbL+0.35*(dbL-stB.smDbL));stB.smDbR=stB.smDbR<-88?dbR:(stB.smDbR+0.35*(dbR-stB.smDbR));stB.smDb=stB.smDb<-88?db:(stB.smDb+0.35*(db-stB.smDb));var den=Math.sqrt(sL*sR);var corr=den>1e-9?Math.max(-1,Math.min(1,sLR/den)):0;var ildX=(rR-rL)/(rL+rR+1e-9);var rM=Math.sqrt(sM*inv),rS=Math.sqrt(sS*inv);var sRat=rS/(rM+rS+1e-9);stB.smCorr+=0.24*(corr-stB.smCorr);stB.smIld+=0.28*(ildX-stB.smIld);stB.smSRat+=0.22*(sRat-stB.smSRat);var haasMs=stB._lH||0;stB._ht=(stB._ht+1)&1;if(!noH&&rL>0.002&&rR>0.002&&sRat>0.045){if(stB._ht===0){haasMs=0;var maxLg=Math.min(420,Math.round(sr*0.0095)),bLg=0,bC=corr;for(var lg=-maxLg;lg<=maxLg;lg+=12){var num=0,e1=0,e2=0,i0=lg<0?-lg:0,i1=lg>0?N-lg:N;for(var j=i0;j<i1;j+=6){var a=bL[j],b=bR[j+lg];num+=a*b;e1+=a*a;e2+=b*b;}var c=num/Math.sqrt(e1*e2+1e-9);if(c>bC){bC=c;bLg=lg;}}var f0=Math.max(-maxLg,bLg-10),f1=Math.min(maxLg,bLg+10),bLg2=bLg,bC2=bC;for(var lg2=f0;lg2<=f1;lg2+=2){var num2=0,e12=0,e22=0,j0=lg2<0?-lg2:0,j1=lg2>0?N-lg2:N;for(var j2=j0;j2<j1;j2+=3){var a2=bL[j2],b2=bR[j2+lg2];num2+=a2*b2;e12+=a2*a2;e22+=b2*b2;}var c2=num2/Math.sqrt(e12*e22+1e-9);if(c2>bC2){bC2=c2;bLg2=lg2;}}if(bC2>0.65&&bC2>corr+0.14&&Math.abs(bLg2)>=3)haasMs=(bLg2/sr)*1000;stB._lH=haasMs;}}else if(noH||sRat<=0.045){haasMs=0;stB._lH=0;}if(Math.abs(haasMs)>=0.25){stB.haasN=Math.min(6,stB.haasN+1);stB.smHaas+=0.35*(haasMs-stB.smHaas);}else{stB.haasN=Math.max(0,stB.haasN-1);if(stB.haasN===0)stB.smHaas*=0.55;}var effHaas=stB.haasN>=2?stB.smHaas:0;var itdX=Math.abs(effHaas)>=0.3?Math.max(-0.85,Math.min(0.85,-effHaas/6)):0;var cleanIld=Math.abs(stB.smIld)<0.04?0:stB.smIld;var panX=Math.max(-1,Math.min(1,cleanIld+(1-Math.abs(cleanIld))*itdX*0.72));var rawMode=stB.curMode,rawCls=stB.curCls;if(stB.smDbL-stB.smDbR>18){rawMode='SOLO IZQ';rawCls='mn';}else if(stB.smDbR-stB.smDbL>18){rawMode='SOLO DER';rawCls='mn';}else if(stB.smCorr<-0.45){rawMode='FASE INV';rawCls='ph';}else if(Math.abs(effHaas)>=0.35){rawMode='ESTEREO';rawCls='st';}else if(stB.smSRat<0.042&&Math.abs(stB.smIld)<0.055){rawMode='MONO';rawCls='mn';}else if(stB.smCorr>0.935&&Math.abs(stB.smIld)>=0.055){rawMode='PAN MONO';rawCls='mn';}else if(stB.smSRat>=0.058&&stB.smCorr<=0.935){rawMode='ESTEREO';rawCls='st';}else if(rawMode==='SILENCIO'){rawMode=Math.abs(stB.smIld)>=0.055?'PAN MONO':'MONO';rawCls='mn';}if(rawMode===stB.candMode)stB.candN++;else{stB.candMode=rawMode;stB.candN=1;}if(stB.curMode==='SILENCIO'||stB.candN>=3){stB.curMode=rawMode;stB.curCls=rawCls;}var yVal=0,yTxt='CENTRO';if(isSelf&&typeof P!=='undefined'){if(cMode==='OFF'){var ep=1+(P.micCombinePos?0.35:0);var yL=(P.micPosY||0)*ep+(P.micAutoPan?Math.sin(performance.now()*0.001*6.283185*(P.micYModSpeed||0.5))*Math.min(P.micYMod||0,5):0);var zL=(P.micPosZ||0)*ep;yVal=Math.max(-1,Math.min(1,yL/10));yTxt=yVal>0.12?'ARRIBA':(yVal<-0.12?'ABAJO':'CENTRO');var zTxt=zL>0.5?'FRENTE':(zL<-0.5?'ATRAS':'CENTRO');out.ax='Y:'+yTxt+' \u2022 Z:'+zTxt;}else{out.ax='COUNTER: '+(window.__yexCounterActiveStance||cMode);}}else{yVal=0;yTxt='CENTRO';var dist=db>-14?'CERCA':(db>-28?'MEDIO':'LEJOS');out.ax='2D (L/R) \u2022 '+dist;}stB.smX+=0.32*(panX-stB.smX);if(Math.abs(stB.smX)<0.025&&panX===0)stB.smX=0;stB.smY+=0.25*(yVal-stB.smY);var hTxt=stB.smX<-0.72?'IZQ EXTREMA':(stB.smX<-0.12?'IZQUIERDA':(stB.smX>0.72?'DER EXTREMA':(stB.smX>0.12?'DERECHA':'CENTRO')));var dir=(yTxt==='CENTRO')?hTxt:(hTxt==='CENTRO'?yTxt:(hTxt+' \u2022 '+yTxt));stB.lastDir=dir;stB.lastAx=out.ax;if(keepWave){focL.set(bL);focR.set(bR);}out.dbL=stB.smDbL;out.dbR=stB.smDbR;out.db=stB.smDb;out.panX=stB.smX;out.y=stB.smY;out.haasMs=effHaas;out.width=Math.min(100,Math.round(stB.smSRat*200));out.corr=stB.smCorr;out.mode=stB.curMode;out.cls=stB.curCls;out.dir=dir;return out;};var scanEnemies=function(noH){var rg=window.__yexEnemyRig;var act=[],vis=[],foc=null,focTk=null,totN=0;if(!rg||!rg.tracks)return{act:act,vis:vis,foc:null,focTk:null,totN:0};var now=performance.now(),ks=Object.keys(rg.tracks);for(var k=0;k<ks.length;k++){var id=ks[k],tk=rg.tracks[id];if(!tk||!tk.track||tk.track.readyState==='ended'){delete rg.tracks[id];delete enStates[id];continue;}totN++;var stB=enStates[id];if(!stB){stB=mkState(false);enStates[id]=stB;}var ci=((tk.num||1)-1)%EN_COLS.length;var d=analyzeOne(tk,stB,false,noH,false);d.id=id;d.num=tk.num||1;d.tag=tk.tag||('E'+d.num);d.name=resolveName(tk);d.col=EN_COLS[ci][0];d.glow=EN_COLS[ci][1];d.tr=stB.tr;d.tk=tk;d.recent=(!d.active&&(now-stB.lastAct)<2400);if(d.active)act.push(d);if(d.active||d.recent)vis.push(d);}Object.keys(enStates).forEach(function(id){if(!rg.tracks[id])delete enStates[id];});vis.sort(function(a,b){if(a.id===lockedId)return -1;if(b.id===lockedId)return 1;if(a.active!==b.active)return a.active?-1:1;return b.db-a.db;});if(vis.length>6)vis.length=6;if(lockedId){for(var m=0;m<act.length;m++){if(act[m].id===lockedId){foc=act[m];focTk=act[m].tk;break;}}}if(!foc&&act.length){act.sort(function(a,b){return b.db-a.db;});foc=act[0];focTk=act[0].tk;}if(focTk&&focTk.anL&&focTk.anR&&showVec){focTk.anL.getFloatTimeDomainData(focL);focTk.anR.getFloatTimeDomainData(focR);}return{act:act,vis:vis,foc:foc,focTk:focTk,totN:totN};};var getOrMakeRow=function(d){var row=enRows[d.id];if(row)return row;var el=document.createElement('div');el.className='yr-erow';el.style.setProperty('--yr-c',d.col);el.innerHTML='<div class="yr-erow-top"><div class="yr-erow-id"><span class="yr-etag"></span><span class="yr-ename"></span><span class="yr-edir"></span></div><div class="yr-bdgs"><span class="yr-bdg sl"></span></div></div><div class="yr-bars"><div class="yr-brow"><span class="yr-blbl">L</span><div class="yr-btrk"><div class="yr-bfil"></div></div><span class="yr-bdb"></span></div><div class="yr-brow"><span class="yr-blbl">R</span><div class="yr-btrk"><div class="yr-bfil"></div></div><span class="yr-bdb"></span></div></div><div class="yr-emeta"><span></span><span></span></div>';el.onclick=function(){if(lockedId===d.id){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');}else{lockedId=d.id;eLockBtn.textContent='FIJADO: '+d.tag;eLockBtn.classList.add('on');pushLog('OBJ','Objetivo fijado en '+d.tag+(d.name?' ('+d.name+')':''));}};var bdg=el.querySelector('.yr-bdg'),fils=el.querySelectorAll('.yr-bfil'),dbs=el.querySelectorAll('.yr-bdb'),mts=el.querySelectorAll('.yr-emeta span');row={el:el,tag:el.querySelector('.yr-etag'),name:el.querySelector('.yr-ename'),dir:el.querySelector('.yr-edir'),bdg:bdg,bL:fils[0],bR:fils[1],dL:dbs[0],dR:dbs[1],m1:mts[0],m2:mts[1]};enRows[d.id]=row;return row;};var paintEnemyList=function(scan){var vis=scan.vis,actN=scan.act.length,totN=scan.totN;eTitEl.textContent='ENEMIGOS EN VIVO ('+actN+'/'+totN+')';eCntEl.textContent=actN+(actN===1?' ENEMIGO':' ENEMIGOS');if(lockedId&&!enStates[lockedId]){lockedId='';eLockBtn.textContent='OBJ: AUTO';eLockBtn.classList.remove('on');}var keep={};eEmptyEl.style.display=vis.length?'none':'block';if(!vis.length)eEmptyEl.textContent=totN?('Silencio \u2022 '+totN+' pista(s) WebRTC listas (toca un enemigo al hablar)'):'Esperando audio WebRTC (entra a voz tras activar el hook).';for(var i=0;i<vis.length;i++){var d=vis[i];keep[d.id]=true;var r=getOrMakeRow(d);r.el.classList.toggle('dim',!d.active);r.el.classList.toggle('lk',d.id===lockedId);r.tag.textContent=d.tag;r.name.textContent=d.name||'';r.name.style.display=d.name?'inline':'none';r.dir.textContent=d.dir;r.bdg.textContent=d.mode;r.bdg.className='yr-bdg '+d.cls;var pL=Math.max(0,Math.min(100,(d.dbL+60)/60*100)),pR=Math.max(0,Math.min(100,(d.dbR+60)/60*100));r.bL.style.width=pL.toFixed(0)+'\x25';r.bR.style.width=pR.toFixed(0)+'\x25';r.dL.textContent=d.dbL<=-90?'-inf':d.dbL.toFixed(0)+'dB';r.dR.textContent=d.dbR<=-90?'-inf':d.dbR.toFixed(0)+'dB';var pp=Math.round(Math.abs(d.panX)*100);var pStr=pp<4?'C 0\x25':((d.panX<0?'L ':'R ')+pp+'\x25');var hStr=Math.abs(d.haasMs)<0.3?'0ms':((d.haasMs>0?'L':'R')+Math.abs(d.haasMs).toFixed(1)+'ms');r.m1.textContent='PAN '+pStr+' \u2022 HAAS '+hStr+' \u2022 W '+d.width+'\x25';r.m2.textContent='F '+(d.corr>=0?'+':'')+d.corr.toFixed(2)+' \u2022 '+(d.db<=-90?'-inf':d.db.toFixed(0)+'dB');if(r.el.parentNode!==eListEl)eListEl.appendChild(r.el);}Object.keys(enRows).forEach(function(id){if(!keep[id]){if(enRows[id].el.parentNode)enRows[id].el.remove();delete enRows[id];}});};var el=function(id){return rPane.querySelector('\x23yr-'+id);};var uiMe={dir:el('me-dir'),mode:el('me-mode'),bL:el('me-bL'),bR:el('me-bR'),dL:el('me-dL'),dR:el('me-dR'),pan:el('me-pan'),haas:el('me-haas'),wid:el('me-wid'),cor:el('me-cor'),pdot:el('me-pdot'),ax:el('me-ax'),sdp:el('me-sdp')};var tNet=el('t-net'),tGr=el('t-gr'),tEq=el('t-eq'),vsSt=el('vsst'),vsMe=el('vsme');var paintMe=function(d){uiMe.dir.textContent=d.dir;uiMe.mode.textContent=d.mode;uiMe.mode.className='yr-bdg '+d.cls;var pL=Math.max(0,Math.min(100,(d.dbL+60)/60*100)),pR=Math.max(0,Math.min(100,(d.dbR+60)/60*100));uiMe.bL.style.width=pL.toFixed(0)+'\x25';uiMe.bR.style.width=pR.toFixed(0)+'\x25';uiMe.dL.textContent=d.dbL<=-90?'-inf':d.dbL.toFixed(0)+'dB';uiMe.dR.textContent=d.dbR<=-90?'-inf':d.dbR.toFixed(0)+'dB';var pp=Math.round(Math.abs(d.panX)*100);uiMe.pan.textContent=pp<4?'C 0\x25':((d.panX<0?'L ':'R ')+pp+'\x25');uiMe.haas.textContent=Math.abs(d.haasMs)<0.3?'0.0ms':((d.haasMs>0?'L ':'R ')+Math.abs(d.haasMs).toFixed(1)+'ms');uiMe.wid.textContent=d.width+'\x25';uiMe.cor.textContent=(d.corr>=0?'+':'')+d.corr.toFixed(2);uiMe.pdot.style.left=(((d.corr+1)*0.5)*100).toFixed(1)+'\x25';uiMe.ax.textContent=d.ax;};var paintVS=function(dMe,foc){vsEnEl.textContent=foc?(foc.tag+(foc.name?' '+foc.name:'')):'ENEMIGO';if(!dMe.active&&(!foc||!foc.active)){vsSt.textContent='EN ESPERA';vsSt.className='yr-vsst tie';vsMe.style.width='50\x25';return;}if(dMe.active&&(!foc||!foc.active)){vsSt.textContent='YO ACTIVO';vsSt.className='yr-vsst win';vsMe.style.width='82\x25';return;}if(!dMe.active&&foc&&foc.active){vsSt.textContent=foc.tag+' HABLA';vsSt.className='yr-vsst lose';vsMe.style.width='18\x25';return;}var diff=dMe.db-foc.db,pct=Math.max(8,Math.min(92,50+diff*3.2));vsMe.style.width=pct.toFixed(0)+'\x25';if(diff>1.5){vsSt.textContent='GANANDO +'+diff.toFixed(1)+' dB';vsSt.className='yr-vsst win';}else if(diff<-1.5){vsSt.textContent='PERDIENDO '+diff.toFixed(1)+' dB';vsSt.className='yr-vsst lose';}else{vsSt.textContent='EMPATE ('+(diff>=0?'+':'')+diff.toFixed(1)+' dB)';vsSt.className='yr-vsst tie';}};var prevBytes=0,prevTs=0,netKbps=0,netRtt=-1;var pollStats=function(){hookVoiceSsrc();if(typeof NET==='undefined'||!NET.pcs||!NET.pcs.length)return;var pc=NET.pcs[NET.pcs.length-1];if(!pc||pc.connectionState==='closed'||!pc.getStats)return;try{pc.getStats().then(function(rep){rep.forEach(function(r){if(r.type==='outbound-rtp'&&(r.kind==='audio'||r.mediaType==='audio')&&r.bytesSent!==undefined){if(prevTs&&r.timestamp>prevTs){var dt=r.timestamp-prevTs;if(dt>100)netKbps=Math.max(0,Math.min(999,Math.round(((r.bytesSent-prevBytes)*8)/dt)));}prevBytes=r.bytesSent;prevTs=r.timestamp;}else if(r.type==='candidate-pair'&&(r.state==='succeeded'||r.nominated)&&r.currentRoundTripTime!==undefined){netRtt=Math.round(r.currentRoundTripTime*1000);}});if(tNet)tNet.textContent=(netKbps?netKbps+'k':'--')+(netRtt>=0?' \u2022 '+netRtt+'ms':'');}).catch(function(){});}catch(_){}};var cvs=rPane.querySelector('\x23yr-cvs'),hint=rPane.querySelector('\x23yr-hint');var drawRadar=function(scan,dMe){var dpr=Math.min(1.5,window.devicePixelRatio||1);var W=cvs.clientWidth||280,H=cvs.clientHeight||184;if(cvs.width!==Math.round(W*dpr)||cvs.height!==Math.round(H*dpr)){cvs.width=Math.round(W*dpr);cvs.height=Math.round(H*dpr);}var c=cvs.getContext('2d');if(!c)return;c.setTransform(dpr,0,0,dpr,0,0);c.clearRect(0,0,W,H);var cx=W*0.5,cy=H*0.52,R=Math.min(W*0.39,H*0.39);var gk=W+'x'+H+'x'+dpr;if(cvs._gk!==gk){cvs._gk=gk;var gc=cvs._gc||document.createElement('canvas');gc.width=cvs.width;gc.height=cvs.height;var g2=gc.getContext('2d');g2.setTransform(dpr,0,0,dpr,0,0);var bg=g2.createRadialGradient(cx,cy,4,cx,cy,R*1.15);bg.addColorStop(0,'rgba(255,255,255,0.05)');bg.addColorStop(1,'rgba(0,0,0,0.0)');g2.fillStyle=bg;g2.beginPath();g2.arc(cx,cy,R*1.08,0,6.2832);g2.fill();g2.strokeStyle='rgba(255,255,255,0.10)';g2.lineWidth=1;[0.33,0.66,1].forEach(function(f){g2.beginPath();g2.arc(cx,cy,R*f,0,6.2832);g2.stroke();});g2.beginPath();g2.moveTo(cx-R,cy);g2.lineTo(cx+R,cy);g2.moveTo(cx,cy-R);g2.lineTo(cx,cy+R);g2.stroke();g2.strokeStyle='rgba(255,255,255,0.05)';var dg=R*0.7071;g2.beginPath();g2.moveTo(cx-dg,cy-dg);g2.lineTo(cx+dg,cy+dg);g2.moveTo(cx+dg,cy-dg);g2.lineTo(cx-dg,cy+dg);g2.stroke();g2.fillStyle='rgba(255,255,255,0.45)';g2.font='700 8px -apple-system,sans-serif';g2.textAlign='center';g2.fillText('ARRIBA',cx,cy-R-5);g2.fillText('ABAJO',cx,cy+R+11);g2.textAlign='right';g2.fillText('IZQ',cx-R-6,cy+3);g2.textAlign='left';g2.fillText('DER',cx+R+6,cy+3);cvs._gc=gc;}if(cvs._gc)c.drawImage(cvs._gc,0,0,W,H);if(showVec){var drawV=function(bL,bR,col){c.strokeStyle=col;c.lineWidth=1.1;c.beginPath();for(var i=0;i<512;i+=8){var l=bL[i],r=bR[i];var vx=Math.max(-1,Math.min(1,(r-l)*1.8)),vy=Math.max(-1,Math.min(1,(l+r)*1.1));var px=cx+vx*R*0.88,py=cy-vy*R*0.88;if(i===0)c.moveTo(px,py);else c.lineTo(px,py);}c.stroke();};if(scan.foc&&scan.foc.active)drawV(focL,focR,'rgba(255,62,108,0.28)');if(dMe.active)drawV(dMe.tL,dMe.tR,'rgba(0,224,255,0.30)');}var placedX=[];for(var e=0;e<scan.act.length;e++){var en=scan.act[e];var bx=cx+en.panX*R*0.90,by=cy;var colCnt=0;for(var p0=0;p0<placedX.length;p0++){if(Math.abs(placedX[p0]-bx)<18)colCnt++;}placedX.push(bx);if(colCnt>0)by+=((colCnt&1)?-1:1)*Math.ceil(colCnt*0.5)*7;en.tr.push({x:bx,y:by});if(en.tr.length>14)en.tr.shift();for(var t=1;t<en.tr.length;t++){c.strokeStyle=en.glow;c.globalAlpha=(t/en.tr.length)*0.45;c.lineWidth=1.8;c.beginPath();c.moveTo(en.tr[t-1].x,en.tr[t-1].y);c.lineTo(en.tr[t].x,en.tr[t].y);c.stroke();}c.globalAlpha=1;if(en.width>14){var sw=Math.min(R*0.62,(en.width/100)*R*0.52);c.strokeStyle=en.col;c.globalAlpha=0.35;c.lineWidth=3;c.beginPath();c.moveTo(bx-sw,by);c.lineTo(bx+sw,by);c.stroke();c.globalAlpha=1;}c.setLineDash([3,3]);c.strokeStyle=en.glow;c.lineWidth=1;c.beginPath();c.moveTo(cx,cy);c.lineTo(bx,by);c.stroke();c.setLineDash([]);c.fillStyle=en.glow;c.beginPath();c.arc(bx,by,10,0,6.2832);c.fill();c.strokeStyle=en.col;c.lineWidth=1.5;c.beginPath();c.arc(bx,by,7,0,6.2832);c.stroke();if(scan.foc&&en.id===scan.foc.id){c.strokeStyle='rgba(255,255,255,0.75)';c.lineWidth=1;c.beginPath();c.arc(bx,by,11.5,0,6.2832);c.stroke();}c.fillStyle=en.col;c.beginPath();c.arc(bx,by,3.4,0,6.2832);c.fill();c.fillStyle='rgba(255,255,255,0.95)';c.font='800 8px -apple-system,sans-serif';c.textAlign='center';c.fillText(en.tag,bx,by-11-(colCnt*8));}if(dMe.active){var mx=cx+dMe.panX*R*0.92,my=cy-dMe.y*R*0.88;trMe.push({x:mx,y:my});if(trMe.length>14)trMe.shift();for(var t2=1;t2<trMe.length;t2++){c.strokeStyle='rgba(0,224,255,0.22)';c.globalAlpha=(t2/trMe.length)*0.45;c.lineWidth=2;c.beginPath();c.moveTo(trMe[t2-1].x,trMe[t2-1].y);c.lineTo(trMe[t2].x,trMe[t2].y);c.stroke();}c.globalAlpha=1;if(dMe.width>14){var sw2=Math.min(R*0.65,(dMe.width/100)*R*0.55);c.strokeStyle='rgb(0,224,255)';c.globalAlpha=0.35;c.lineWidth=3;c.beginPath();c.moveTo(mx-sw2,my);c.lineTo(mx+sw2,my);c.stroke();c.globalAlpha=1;}c.setLineDash([3,3]);c.strokeStyle='rgba(0,224,255,0.24)';c.lineWidth=1;c.beginPath();c.moveTo(cx,cy);c.lineTo(mx,my);c.stroke();c.setLineDash([]);c.fillStyle='rgba(0,224,255,0.22)';c.beginPath();c.arc(mx,my,11,0,6.2832);c.fill();c.strokeStyle='rgb(0,224,255)';c.lineWidth=1.5;c.beginPath();c.arc(mx,my,7.5,0,6.2832);c.stroke();c.fillStyle='rgb(0,224,255)';c.beginPath();c.arc(mx,my,3.6,0,6.2832);c.fill();c.fillStyle='rgba(255,255,255,0.95)';c.font='800 8.5px -apple-system,sans-serif';c.textAlign='center';c.fillText('YO',mx,my+19);}else if(trMe.length){trMe.shift();}};var rafId=0,lastT=0,lastDraw=0;var startRadar=function(){if(!rafId&&!window.__yex_killed)rafId=requestAnimationFrame(loop);};var loop=function(now){if(window.__yex_killed||document.hidden||root.classList.contains('ym-min')||!rPane.classList.contains('on')){rafId=0;return;}rafId=requestAnimationFrame(loop);if(now-lastT<65)return;lastT=now;lastDraw=now;bindGR();hookVoiceSsrc();var sRig=ensureSelfRig();var scan=scanEnemies(false);var dMe=analyzeOne(sRig,stMe,true,false,false);runAutoEq(scan.focTk,scan.foc);evalAutoMulti(scan.act,scan.foc);paintEnemyList(scan);paintMe(dMe);paintVS(dMe,scan.foc);if(tGr)tGr.textContent=liveGR.toFixed(1)+' dB';if(tEq)tEq.textContent=(curEqHz/1000).toFixed(1)+' kHz';if(typeof NET!=='undefined'){if(NET.status==='ok'){uiMe.sdp.textContent='SDP ST';uiMe.sdp.className='yr-bdg st';}else if(NET.status==='bad'){uiMe.sdp.textContent='SDP MONO';uiMe.sdp.className='yr-bdg ph';}else{uiMe.sdp.textContent='SIN RED';uiMe.sdp.className='yr-bdg sl';}}hint.textContent=scan.totN?('Multi-Radar: '+scan.act.length+' hablando / '+scan.totN+' en sala \u2022 APEX '+(cAoOn.checked?'ON':'OFF')):'Esperando audio WebRTC (entra a voz tras activar el hook).';drawRadar(scan,dMe);};if(rPane.classList.contains('on'))startRadar();rTab.addEventListener('click',startRadar);var _pe=root.querySelector('\x23ym-p-exp');if(_pe)_pe.addEventListener('click',function(){setTimeout(startRadar,40);});document.addEventListener('visibilitychange',function(){if(!document.hidden)startRadar();});if(window.__yexAutoTick)clearInterval(window.__yexAutoTick);if(window.__landerHookUIMode!=="stealth-ui")window.__yexAutoTick=setInterval(function(){if(window.__yex_killed){clearInterval(window.__yexAutoTick);window.__yexAutoTick=null;return;}if(document.hidden)return;var nA=(cMode==='AUTO'||cMode==='EVADIR'||cMode==='PERSEGUIR'),nE=(typeof P==='undefined'||P.aoAutoEq!==false)&&(typeof P==='undefined'||P.antiOvertalk!==false);if(!nA&&!nE)return;if((performance.now()-lastDraw)>190){var eRig=window.__yexEnemyRig||null;if(eRig&&eRig.tracks&&Object.keys(eRig.tracks).length){var sc=scanEnemies(!nA);if(nE)runAutoEq(sc.focTk,sc.foc);if(nA)evalAutoMulti(sc.act,sc.foc);}}},150);if(window.__yexBoostTick)clearInterval(window.__yexBoostTick);if(window.__landerHookUIMode!=="stealth-ui")window.__yexBoostTick=setInterval(function(){if(window.__yex_killed){clearInterval(window.__yexBoostTick);window.__yexBoostTick=null;return;}if(typeof P!=='undefined'&&P.antiOvertalk)boostSenders();if(!document.hidden&&!root.classList.contains('ym-min')&&rPane.classList.contains('on'))pollStats();},4500);var prevStop=window.__yexBgStop;window.__yexBgStop=function(){if(rafId){cancelAnimationFrame(rafId);rafId=0;}if(window.__yexAutoTick){clearInterval(window.__yexAutoTick);window.__yexAutoTick=null;}if(window.__yexBoostTick){clearInterval(window.__yexBoostTick);window.__yexBoostTick=null;}if(window.__yexOppLoop){clearInterval(window.__yexOppLoop);window.__yexOppLoop=null;}var rg=window.__yexEnemyRig;if(rg&&rg.tracks){Object.keys(rg.tracks).forEach(function(k){var t=rg.tracks[k];try{t.src.disconnect();t.up.disconnect();if(t.sp)t.sp.disconnect();t.el.pause();t.el.srcObject=null;t.el.remove();}catch(_){}});rg.tracks={};}var sr2=window.__yexSelfRig;if(sr2){try{sr2.tap.disconnect(sr2.bus);sr2.bus.disconnect();sr2.split.disconnect();}catch(_){}window.__yexSelfRig=null;}var pcEl=document.getElementById('ym-pcnt');if(pcEl)pcEl.remove();var rc=document.getElementById('yex-radar-css');if(rc)rc.remove();window.__yexRadarInit=false;if(prevStop)try{prevStop();}catch(_){}};})();}catch(e){yexErr('radar',e);}try{(function __yexGainEngine(){if(window.__yexGainInit)return;window.__yexGainInit=true;var syncInp=function(id,val){var el=document.getElementById(id);if(!el)return;if(el.type==='checkbox'){el.checked=!!val;return;}el.value=val;try{el.style.setProperty('--value',((parseFloat(el.value)-parseFloat(el.min))/(parseFloat(el.max)-parseFloat(el.min))*100)+'\x25');}catch(_){}};try{if(!localStorage.getItem('yex_clean_v4')){P.antiOvertalk=false;P.loudMax=false;if(P.loudDrive===24)P.loudDrive=80;if(P.aoSide===1.15)P.aoSide=1.0;syncInp('yr-aoOn',false);syncInp('loudMax',false);syncInp('loudDrive',P.loudDrive);C.saveParams();localStorage.setItem('yex_clean_v4','1');if(window.__yexSyncAO)window.__yexSyncAO();}}catch(_){}var fmtOne=function(id){var el=document.getElementById(id),vl=document.getElementById('v-'+id);if(!el||!vl)return;var v=parseFloat(el.value);if(isNaN(v))return;var sg=v>0?'+':'';if(id==='gain'||id==='eqBody'||id==='eqMud'||id==='eqPresence'||id==='eqBite'||id==='bassGain'||id==='trebleGain')vl.textContent=sg+v.toFixed(1)+' dB';else if(id==='loudDrive'||id==='loudPres'||id==='mp3DbBoost'||id==='krystalDrive'||id==='micReverbCounterThreshold')vl.textContent=sg+Math.round(v)+' dB';else if(id==='krystalMix')vl.textContent='+'+(v*15).toFixed(1)+' dB';else if(id==='loudHP'||id==='krystalTone'||id==='krystalWTone')vl.textContent=Math.round(v)+' Hz';};var fmtAll=function(){['gain','loudDrive','loudPres','loudHP','mp3DbBoost','eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain','krystalDrive','krystalTone','krystalMix','krystalWTone','micReverbCounterThreshold'].forEach(fmtOne);};var rootEl=document.getElementById('yex-root');if(rootEl){var onEv=function(e){if(e.target&&e.target.id)setTimeout(function(){fmtOne(e.target.id);},2);};rootEl.addEventListener('input',onEv);rootEl.addEventListener('change',onEv);}var bP2=document.getElementById('btnPreset2');if(bP2)bP2.addEventListener('click',function(){setTimeout(fmtAll,15);});setTimeout(fmtAll,50);var rewireOut=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||!b.dest)return;if(b._gainFixWired)return;var lastNode=C._force2chNode||C.stereoMaxNode||C.finalGain;if(!lastNode)return;b._gainFixWired=true;var postAtten=ctx.createGain();postAtten.channelCount=2;postAtten.channelCountMode='explicit';postAtten.channelInterpretation='speakers';postAtten.gain.value=1;try{lastNode.disconnect(b.dest);}catch(_){}if(C.discordInputVolGain){try{lastNode.disconnect(C.discordInputVolGain);}catch(_){}try{C.discordInputVolGain.disconnect(b.dest);}catch(_){}}else{C.discordInputVolGain=ctx.createGain();C.discordInputVolGain.channelCount=2;C.discordInputVolGain.channelCountMode='explicit';C.discordInputVolGain.channelInterpretation='speakers';}var initV=(typeof window.__landerDiscordInputVol==='number'&&isFinite(window.__landerDiscordInputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordInputVol)):1.0;C.discordInputVolGain.gain.value=(initV<=0.004)?0:initV;lastNode.connect(postAtten);postAtten.connect(C.discordInputVolGain);C.discordInputVolGain.connect(b.dest);C._postAtten=postAtten;b.discordInputVolGain=C.discordInputVolGain;b._finalTap=C.discordInputVolGain;if(C.selfMonitorGain){try{C.selfMonitorGain.gain.value=0;C.selfMonitorGain.disconnect();}catch(_){}}var newMon=ctx.createGain();newMon.channelCount=2;newMon.channelCountMode='explicit';newMon.channelInterpretation='speakers';newMon.gain.value=P.selfMonitor?P.selfMonitorVol:0;C.discordInputVolGain.connect(newMon);newMon.connect(ctx.destination);C.selfMonitorGain=newMon;b.selfMonitorGain=newMon;if(C.micLevelAnalyser){try{if(b.n_mic_gain)b.n_mic_gain.disconnect(C.micLevelAnalyser);}catch(_){}}var newAn=ctx.createAnalyser();newAn.fftSize=512;C.discordInputVolGain.connect(newAn);C.micLevelAnalyser=newAn;if(C.startMeter)C.startMeter();try{var newRec=ctx.createMediaStreamDestination();newRec.channelCount=2;newRec.channelCountMode='explicit';newRec.channelInterpretation='speakers';C.discordInputVolGain.connect(newRec);C.micRecordStream=newRec.stream;b._recDest=newRec;}catch(_){}if(b.overDist)b.overDist.oversample='none';if(b.krystalWShaper)b.krystalWShaper.oversample='none';if(b.loudShaper)b.loudShaper.oversample='none';};var clamp=function(v,lo,hi){return Math.max(lo,Math.min(hi,v));};var applyStack=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx)return;if(!b._gainFixWired)rewireOut();var p=P,t0=ctx.currentTime;var setP=function(pr,v,tc){if(!pr||!Number.isFinite(v))return;try{if(pr.cancelScheduledValues)pr.cancelScheduledValues(t0);if(tc&&pr.setTargetAtTime)pr.setTargetAtTime(v,t0,tc);else pr.value=v;}catch(_){try{pr.value=v;}catch(__){}}};if(b.n_bass)setP(b.n_bass.frequency,p.preset1Active?188:80,0.015);var b1=p.eqBody,b2=p.eqMud,b3=p.eqPresence,b5=p.eqBite,b4=2;if(p.preset2Active&&!p.micYetiClassic){b1=2;b2=-3;b3=3.5;b5=2;}else if(p.micYetiClassic){b1=4;b2=-3;b3=3;b5=2;}if(p.useBlazin){b1-=1.9;b2-=3.7;b3+=2.2;b4=4.4;b5+=2.8;}if(p.useOverMode)b4=p.useBlazin?6.4:6;if(b.eq1)setP(b.eq1.gain,clamp(b1,-24,24),0.015);if(b.eq2)setP(b.eq2.gain,clamp(b2,-24,24),0.015);if(b.eq3)setP(b.eq3.gain,clamp(b3,-24,24),0.015);if(b.eq4)setP(b.eq4.gain,clamp(b4,-12,15),0.015);if(b.eq5)setP(b.eq5.gain,clamp(b5,-24,24),0.015);if(b.bassShelf)setP(b.bassShelf.gain,clamp((p.preset2Active&&!p.micYetiClassic)?2:p.bassGain,-18,18),0.015);if(b.trebleShelf)setP(b.trebleShelf.gain,clamp((p.preset2Active&&!p.micYetiClassic)?2:p.trebleGain,-18,18),0.015);if(b.preamp)setP(b.preamp.gain,p.preset2Active?Math.pow(10,2.5/20):1,0.015);var gDb=p.gain||0;var posDb=gDb>0?gDb:0;var driveLin=Math.pow(10,clamp(gDb,-40,100)/20);var blazG=p.useBlazin?Math.pow(10,clamp(15+gDb*0.5,-20,65)/20):1;if(b.blazinPreamp)setP(b.blazinPreamp.gain,blazG,0.015);if(p.useOverMode){if(b.overDist){b.overDist.oversample='none';if(C._curves&&C._curves.overDist&&b.overDist.curve!==C._curves.overDist)b.overDist.curve=C._curves.overDist;}if(b.overLimiter){b.overLimiter.ratio.value=4;b.overLimiter.threshold.value=-6;b.overLimiter.knee.value=clamp(p.clipKnee||5,0,40);b.overLimiter.attack.value=0.003;b.overLimiter.release.value=0.12;}if(b.n_gain)setP(b.n_gain.gain,Math.min(p.micDrive||60,80)*0.15*(gDb<0?driveLin:1),0.015);if(C.overMakeup)setP(C.overMakeup.gain,5,0.015);}else{if(b.overDist&&b.overDist.curve!==null)b.overDist.curve=null;if(b.overLimiter){b.overLimiter.ratio.value=1;b.overLimiter.threshold.value=0;b.overLimiter.knee.value=0;}if(b.n_gain)setP(b.n_gain.gain,driveLin,0.015);if(C.overMakeup)setP(C.overMakeup.gain,1,0.015);}if(C.hardClipperNode&&C.hardClipperNode.parameters){var pd=C.hardClipperNode.parameters.get('drive');if(pd)pd.value=1;}if(C.clipperMakeup)setP(C.clipperMakeup.gain,2.5,0.015);if(b.sweetPreampNode){if(p.useSweetChain){setP(b.sweetPreampNode.gain,Math.pow(10,37.4/20),0.015);setP(b.sweetLowShelf.gain,0.29,0.015);setP(b.sweetMidPeak.gain,0.08,0.015);setP(b.sweetHighShelf.gain,3.4,0.015);setP(b.sweetGainNode.gain,Math.pow(10,4.8/20),0.015);}else{setP(b.sweetPreampNode.gain,1,0.015);setP(b.sweetLowShelf.gain,0,0.015);setP(b.sweetMidPeak.gain,0,0.015);setP(b.sweetHighShelf.gain,0,0.015);setP(b.sweetGainNode.gain,1,0.015);}}if(C.krystalLow&&C.krystalMid&&C.krystalHigh){if(p.krystalEnabled){setP(C.krystalLow.gain,clamp(p.krystalDrive,-15,15),0.015);setP(C.krystalHigh.frequency,clamp(p.krystalTone,100,10000),0.015);setP(C.krystalHigh.gain,clamp((p.krystalMix||0)*15,0,15),0.015);setP(C.krystalMid.gain,0,0.015);}else{setP(C.krystalLow.gain,0,0.015);setP(C.krystalMid.gain,0,0.015);setP(C.krystalHigh.gain,0,0.015);}}if(C.krystalWShaper){C.krystalWShaper.oversample='none';var kd=Math.round(p.krystalWDrive||0);if(C._krD!==kd||C._krOn!==!!p.krystalEnabled){C.krystalWShaper.curve=p.krystalEnabled?C.makeKrystalCurve(kd):null;C._krD=kd;C._krOn=!!p.krystalEnabled;}if(C.krystalWTone)setP(C.krystalWTone.frequency,clamp(p.krystalWTone,100,10000),0.015);}if(C.krystalWMix&&C.krystalWDry){var kw=p.krystalEnabled?(p.krystalWMix||0):0;setP(C.krystalWMix.gain,kw,0.015);setP(C.krystalWDry.gain,p.krystalEnabled?Math.max(0.15,1-kw):1,0.015);}if(C.preStereoBoost)setP(C.preStereoBoost.gain,1,0.015);if(b.n_mic_gain)setP(b.n_mic_gain.gain,p.krystalEnabled?10:1,0.015);var baseM=4+posDb/6;if(p.useOverMode)baseM=8+posDb/3;if(p.useSweetChain)baseM=6+posDb/3;if(p.krystalEnabled)baseM*=8;if(gDb<0)baseM=Math.max(0.05,4*Math.pow(10,gDb/20));baseM=Math.min(baseM,2000);if(C.masterMakeup)setP(C.masterMakeup.gain,baseM,0.02);if(C.masterLimiter){C.masterLimiter.threshold.value=-1;C.masterLimiter.knee.value=0;C.masterLimiter.ratio.value=20;C.masterLimiter.attack.value=0.001;C.masterLimiter.release.value=0.05;}if(C.finalGain)setP(C.finalGain.gain,1.0,0.015);var lm=!!p.loudMax;var lmDriveEff=clamp((p.loudDrive||0)+(gDb<0?gDb*2.0:0),0,100);if(b.loudPre&&b.loudBypass&&b.loudOut){setP(b.loudBypass.gain,lm?0:1,0.01);setP(b.loudOut.gain,lm?1:0,0.01);setP(b.loudHP.frequency,clamp(p.loudHP||150,20,400),0.015);setP(b.loudPres.gain,clamp(p.loudPres||0,0,15),0.015);setP(b.loudPre.gain,Math.pow(10,lmDriveEff/20),0.012);if(b.loudShaper){var hc=C.makeHardClipCurve();if(b.loudShaper.curve!==hc)b.loudShaper.curve=hc;b.loudShaper.oversample='none';}}if(C._postAtten){var att=(lm&&gDb<-20)?Math.pow(10,(gDb+20)/20):1.0;setP(C._postAtten.gain,att,0.015);}var aoActive=!!(C.stereoMaxNode&&p.antiOvertalk);var totalDownDb=Math.max(0,posDb+(lm?lmDriveEff:0)+(aoActive?(p.aoDrive||18):0)+(p.useBlazin?15:0)+(p.useOverMode?10:0));if(C.micGateNode&&C.micGateNode.port){try{C.micGateNode.port.postMessage({amount:p.rrnoise||0,enabled:(p.rrnoise||0)>0.001,boostDb:totalDownDb});}catch(_){}}var mp3Lin=Math.min(400,(p.mp3Vol||1)*Math.pow(10,clamp(p.mp3DbBoost||0,0,48)/20));var doSwap=C._swapActive;if(C.mp3Nodes&&C.mp3Nodes.input)C.mp3Nodes.input.gain.value=(C.isMp3Playing&&!doSwap)?mp3Lin:0;if(C.mp3InputNode2)C.mp3InputNode2.gain.value=(doSwap&&C.isMp3Playing2)?mp3Lin:0;};var origBuild=C.build;C.build=function(stream){return origBuild.call(this,stream).then(function(outStream){try{rewireOut();applyStack();}catch(e){yexErr('gainBuild',e);}return outStream;});};var origUpd=C.update;C.update=function(){origUpd.call(this);try{applyStack();}catch(e){yexErr('gainUpd',e);}};var prevStop=window.__yexBgStop;window.__yexBgStop=function(){window.__yexGainInit=false;if(prevStop)try{prevStop();}catch(_){}};if(window.BienNodes){rewireOut();applyStack();}})();}catch(e){yexErr('gainEng',e);}try{(function __yexMasterFix(){if(window.__yexMasterInit)return;window.__yexMasterInit=true;if(P.realMonTx===undefined)P.realMonTx=true;var oc=document.getElementById('yex-perf-css');if(!oc){var ps=document.createElement('style');ps.id='yex-perf-css';ps.textContent=['\x23yex-root .yx-row,\x23yex-root .yx-chk-row,\x23yex-root .yx-btns button,\x23yex-root .ym-vst,\x23yex-root .ym-crow,\x23yex-root .yr-card,\x23yex-root .yr-erow{backdrop-filter:none!important;-webkit-backdrop-filter:none!important;contain:layout style;}','\x23yex-root .yx-scroll{-webkit-overflow-scrolling:touch;transform:translateZ(0);contain:layout style;}'].join('\n');document.head.appendChild(ps);}if(!window.__yexTxWSHooked&&window.WebSocket){window.__yexTxWSHooked=true;var prevSend=WebSocket.prototype.send;WebSocket.prototype.send=function(data){if(!window.__yex_killed&&typeof data==='string'&&data.charAt(0)==='{'){try{var u=this.url||'';if(u.indexOf('discord')!==-1){var j=JSON.parse(data);if(j&&j.op===4&&j.d&&j.d.self_mute!==undefined){window.__yexSelfMuted=!!j.d.self_mute;window.__yexInVoice=!!j.d.channel_id;if(!j.d.channel_id){window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;}if(window.__yexUpdMon)window.__yexUpdMon();}else if(j&&j.op===5&&j.d&&j.d.speaking!==undefined){if(!this.__yexCloseHooked){this.__yexCloseHooked=true;this.addEventListener('close',function(){if(window.__yexVoiceWS===this){window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;window.__yexInVoice=false;if(window.__yexUpdMon)window.__yexUpdMon();}});}window.__yexVoiceWS=this;window.__yexInVoice=true;window.__yexSeenOp5=true;window.__yexDiscordSpeaking=!!(j.d.speaking&3);if(window.__yexUpdMon)window.__yexUpdMon();}}}catch(_){}}return prevSend.call(this,data);};}var smEl=document.getElementById('selfMonitor');if(smEl&&!document.getElementById('realMonTx')){var smRow=smEl.closest?smEl.closest('.yx-chk-row'):smEl.parentNode;if(smRow&&smRow.parentNode){var r1=document.createElement('div');r1.className='yx-chk-row';r1.innerHTML='<input type="checkbox" id="realMonTx"'+(P.realMonTx?' checked':'')+'><label for="realMonTx">Solo al estar en Verde (TX 100\x25 Real)</label>';var r2=document.createElement('div');r2.id='yex-tx-st';r2.style.cssText='font-size:10px;font-weight:700;padding:5px 10px;margin:-1px 0 6px 0;border-radius:9px;background:rgba(0,0,0,0.32);border:1px solid rgba(255,255,255,0.10);color:rgb(148,163,184);text-align:center;letter-spacing:0.3px;';r2.textContent='PRUEBA LOCAL';smRow.parentNode.insertBefore(r1,smRow.nextSibling);smRow.parentNode.insertBefore(r2,r1.nextSibling);var cb=document.getElementById('realMonTx');if(cb)cb.onchange=function(){P.realMonTx=cb.checked;updateRealMon();if(C&&C.scheduleSave)C.scheduleSave();};}}var lastHeal=0;var healSenders=function(force){var now=performance.now();if(!force&&now-lastHeal<3500)return;lastHeal=now;if((Date.now()-(window.__yexVcSwitchAt||0))<1200)return;var curTr=window.BienNodes&&window.BienNodes.dest&&window.BienNodes.dest.stream.getAudioTracks()[0];if(!curTr||curTr.readyState!=='live'||typeof NET==='undefined'||!NET.pcs)return;var fnRT=window.__yexOrigRT||(window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack);if(!fnRT)return;var pc=window.__yexLatestPC;if(!pc||pc.connectionState!=='connected'||pc.signalingState==='closed')return;try{var sns=pc.getSenders();for(var j=0;j<sns.length;j++){var sn=sns[j],tr=sn&&sn.track;if(tr&&tr.kind==='audio'&&(tr!==curTr||tr.readyState!=='live')){try{fnRT.call(sn,curTr).catch(function(){});}catch(_){}}}}catch(_){}};var getTxState=function(){var pcs=(typeof NET!=='undefined'&&NET.pcs)?NET.pcs:[];var liveN=0,senderLive=false;for(var i=0;i<pcs.length;i++){var pc=pcs[i];try{if(!pc||pc.connectionState==='closed'||pc.signalingState==='closed')continue;liveN++;var sns=pc.getSenders();for(var j=0;j<sns.length;j++){var tr=sns[j]&&sns[j].track;if(tr&&tr.kind==='audio'&&tr.readyState==='live')senderLive=true;}}catch(_){}}var vOpen=!!(window.__yexVoiceWS&&window.__yexVoiceWS.readyState===1);var inCall=vOpen||!!window.__yexInVoice||liveN>0;if(!inCall)return{code:'LOCAL',allow:true,lbl:'PRUEBA LOCAL (Fuera de voz)',col:'\x2394a3b8'};if(window.__yexSelfMuted||(P.micMuted&&!C._swapActive))return{code:'MUTE',allow:false,lbl:'MUTEADO (Nadie te escucha)',col:'\x23f43f5e'};if(liveN>0&&!senderLive){healSenders(false);return{code:'SIN TX',allow:false,lbl:'RECONECTANDO PISTA...',col:'\x23f43f5e'};}if(window.__yexSeenOp5&&!window.__yexDiscordSpeaking)return{code:'NO TX',allow:false,lbl:'NO EN VERDE (Discord no transmite)',col:'\x23f59e0b'};if(window.__yexSeenOp5&&window.__yexDiscordSpeaking)return{code:'TX',allow:true,lbl:'EN VERDE \u2022 TX 100\x25 REAL'+(NET.status==='bad'?' (MONO)':' (STEREO)'),col:'\x2322c55e'};return{code:'VOZ',allow:true,lbl:'EN LLAMADA'+(NET.status==='bad'?' (MONO)':' (STEREO)'),col:'\x2322c55e'};};var lastTxLbl='',lastTxCol='',lastMonTgt=-1;var updateRealMon=function(){var tx=getTxState();window.__yexLastTx=tx;var stEl=document.getElementById('yex-tx-st');if(stEl){if(tx.lbl!==lastTxLbl){stEl.textContent=tx.lbl;lastTxLbl=tx.lbl;}if(tx.col!==lastTxCol){stEl.style.color=tx.col;stEl.style.borderColor=tx.col+'55';lastTxCol=tx.col;}}var ctx=C&&C.engineCtx;if(!ctx)return;var t0=ctx.currentTime;if(C._monMtx&&C._monMtx._isM){C._monMtx._isM=false;C._monMtx.gLL.gain.value=1;C._monMtx.gLR.gain.value=0;C._monMtx.gRL.gain.value=0;C._monMtx.gRR.gain.value=1;}if(C.selfMonitorGain){var allow=P.selfMonitor&&(P.realMonTx===false||tx.allow);var tgt=allow?(P.selfMonitorVol||1):0;if(lastMonTgt!==tgt){lastMonTgt=tgt;try{C.selfMonitorGain.gain.cancelScheduledValues(t0);C.selfMonitorGain.gain.setTargetAtTime(tgt,t0,tgt>0?0.006:0.012);}catch(_){C.selfMonitorGain.gain.value=tgt;}}}};window.__yexUpdMon=updateRealMon;var rvbTimer=null;var syncReverbAndGraph=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx)return;var t0=ctx.currentTime;if(b.overDist)b.overDist.oversample='none';if(C.krystalWShaper)C.krystalWShaper.oversample='none';if(b.loudShaper)b.loudShaper.oversample='none';if(b.micReverb&&b.micStereoFX&&b.micStereoFX.out&&b.micWet&&b.micDry){var on=!!P.micReverb;if(on){var dc=Math.max(0.15,Math.min(3.5,Math.round((P.micReverbDecay||0.4)*4)/4));if(C.lastDecay===null||Math.abs(C.lastDecay-dc)>0.12){if(rvbTimer)clearTimeout(rvbTimer);rvbTimer=setTimeout(function(){rvbTimer=null;var bb=window.BienNodes,cx=C&&C.engineCtx;if(!bb||!cx||!bb.micStereoFX||!bb.micWet)return;try{var oldR=bb.micReverb;var nw=cx.createConvolver();nw.normalize=true;nw.buffer=C.getReverbBuffer(cx,dc);bb.micStereoFX.out.connect(nw);nw.connect(bb.micWet);bb.micReverb=nw;if(oldR){try{bb.micStereoFX.out.disconnect(oldR);}catch(_){}try{oldR.disconnect();}catch(_){}}}catch(_){}},100);}var vol=Math.max(0,Math.min(5,P.micReverbVol||0.6));var wetG=vol*0.8;var dryG=Math.max(0.25,1-vol*0.15);try{b.micDry.gain.cancelScheduledValues(t0);b.micDry.gain.setTargetAtTime(dryG,t0,0.02);}catch(_){b.micDry.gain.value=dryG;}if(!P.micReverbCounter){try{b.micWet.gain.cancelScheduledValues(t0);b.micWet.gain.setTargetAtTime(wetG,t0,0.02);}catch(_){b.micWet.gain.value=wetG;}}}else{try{b.micWet.gain.cancelScheduledValues(t0);b.micWet.gain.setTargetAtTime(0,t0,0.015);}catch(_){b.micWet.gain.value=0;}try{b.micDry.gain.cancelScheduledValues(t0);b.micDry.gain.setTargetAtTime(1,t0,0.015);}catch(_){b.micDry.gain.value=1;}}}var need3D=!!(P.micPosY!==0||P.micPosZ!==0||P.micAutoPan);if(C.preStereoBoost&&b.mic3DInput&&b.micPanner&&b.micInHeadPanner){if(!need3D&&b._g3d!==false){try{C.preStereoBoost.disconnect(b.mic3DInput);}catch(_){}try{b.micPanner.disconnect(b.micInHeadPanner);}catch(_){}if(b.spRefM)try{b.spRefM.disconnect(b.micInHeadPanner);}catch(_){}b._g3d=false;}else if(need3D&&b._g3d===false){try{C.preStereoBoost.connect(b.mic3DInput);}catch(_){}try{b.micPanner.connect(b.micInHeadPanner);}catch(_){}if(b.spRefM)try{b.spRefM.connect(b.micInHeadPanner);}catch(_){}b._g3d=true;}}var needOver=!!P.useOverMode;if(C.overMakeup&&b.overLimiter&&b.micAntiAlias){if(!needOver&&b._gOver!==false){try{C.overMakeup.disconnect(b.overLimiter);}catch(_){}try{b.overLimiter.disconnect(b.micAntiAlias);}catch(_){}try{C.overMakeup.connect(b.micAntiAlias);}catch(_){}b._gOver=false;}else if(needOver&&b._gOver===false){try{C.overMakeup.disconnect(b.micAntiAlias);}catch(_){}try{C.overMakeup.connect(b.overLimiter);}catch(_){}try{b.overLimiter.connect(b.micAntiAlias);}catch(_){}b._gOver=true;}}};var wrapPort=function(node){if(!node||!node.port||node.port.__yxDedup)return;var origPM=node.port.postMessage.bind(node.port),lastKey='';node.port.__yxDedup=true;node.port.postMessage=function(msg){try{var k=JSON.stringify(msg);if(k===lastKey)return;lastKey=k;}catch(_){}return origPM(msg);};};var ensureStereoTap=function(){var bn=window.BienNodes,ctx=C&&C.engineCtx;if(!bn||!ctx)return null;var tap=bn._finalTap||bn._force2chNode||C.finalGain;if(!tap)return null;var rg=window.__yexSelfRig;if(rg&&rg.tap===tap&&rg.ctx===ctx)return rg;if(rg){try{rg.tap.disconnect(rg.bus);}catch(_){}try{rg.bus.disconnect();rg.split.disconnect();}catch(_){}}try{var bus=ctx.createGain();bus.channelCount=2;bus.channelCountMode='explicit';bus.channelInterpretation='speakers';var split=ctx.createChannelSplitter(2),anL=ctx.createAnalyser(),anR=ctx.createAnalyser();anL.fftSize=1024;anR.fftSize=1024;anL.smoothingTimeConstant=0.35;anR.smoothingTimeConstant=0.35;tap.connect(bus);bus.connect(split);split.connect(anL,0);split.connect(anR,1);rg={ctx:ctx,tap:tap,bus:bus,split:split,anL:anL,anR:anR};window.__yexSelfRig=rg;return rg;}catch(_){return null;}};var wireMaster=function(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus)return;wrapPort(C.micPitchNode);wrapPort(C.autoTuneNode);wrapPort(C.micGateNode);wrapPort(C.stereoMaxNode);if(C.micGateNode&&C.micGateNode.setAmount)C.micGateNode.setAmount(P.rrnoise||0);if(!b._masterWired){b._masterWired=true;var tap=b._finalTap||b._force2chNode||C.finalGain;if(tap){if(C.micLevelAnalyser){try{tap.disconnect(C.micLevelAnalyser);}catch(_){}try{C.micLevelAnalyser.disconnect();}catch(_){}}if(C.selfMonitorGain){try{C.selfMonitorGain.gain.value=0;C.selfMonitorGain.disconnect();}catch(_){}}var sp=ctx.createChannelSplitter(2),mg=ctx.createChannelMerger(2);var gLL=ctx.createGain(),gLR=ctx.createGain(),gRL=ctx.createGain(),gRR=ctx.createGain();gLL.gain.value=1;gLR.gain.value=0;gRL.gain.value=0;gRR.gain.value=1;var monG=ctx.createGain();monG.gain.value=0;tap.connect(sp);sp.connect(gLL,0);sp.connect(gLR,0);sp.connect(gRL,1);sp.connect(gRR,1);gLL.connect(mg,0,0);gLR.connect(mg,0,1);gRL.connect(mg,0,0);gRR.connect(mg,0,1);mg.connect(monG);monG.connect(ctx.destination);C.selfMonitorGain=monG;b.selfMonitorGain=monG;C._monMtx={gLL:gLL,gLR:gLR,gRL:gRL,gRR:gRR,_isM:false};lastMonTgt=-1;ensureStereoTap();}}syncReverbAndGraph();if(!window.__landerHookEngineOnly)healSenders(false);updateRealMon();};C.startMeter=function(){if(this.micLevelMeterInterval)clearInterval(this.micLevelMeterInterval);var self=this,meter=document.getElementById('micLevelMeter'),led=document.getElementById('yex-stereoLed'),root=document.getElementById('yex-root'),pDb=document.getElementById('ym-pdb'),pDot=document.getElementById('ym-pdot');if(!meter)return;var bL=new Float32Array(1024),bR=new Float32Array(1024),smRms=-96,pkHold=-96,pkT=0,tick=0,lastTxt='',lastCol='',lastPct=-9,lastPkP=-9,lastLed='',lastNetKey='',wasMin=false;this.micLevelMeterInterval=setInterval(function(){if(window.__yex_killed){clearInterval(self.micLevelMeterInterval);return;}if(document.hidden&&!(P.micReverb&&P.micReverbCounter))return;var rg=ensureStereoTap();if(!rg||!rg.anL||!rg.anR)return;rg.anL.getFloatTimeDomainData(bL);rg.anR.getFloatTimeDomainData(bR);var sL=0,sR=0,pk=0;for(var i=0;i<1024;i+=4){var l=bL[i],r=bR[i];sL+=l*l;sR+=r*r;var al=l<0?-l:l,ar=r<0?-r:r;if(al>pk)pk=al;if(ar>pk)pk=ar;}var rms=Math.sqrt(0.5*(sL+sR)/256),rmsDb=rms>1e-5?20*Math.log10(rms):-96,pkDb=pk>1e-5?20*Math.log10(pk):-96;if(rmsDb>-65)smRms=smRms<-75?rmsDb:(smRms+(rmsDb-smRms)*(rmsDb>smRms?0.62:0.24));else smRms=Math.max(-96,smRms-5);var now=performance.now();if(pkDb>=pkHold){pkHold=pkDb;pkT=now;}else if(now-pkT>1100){pkHold=Math.max(pkDb,pkHold-2.8);}var bb=window.BienNodes;if(bb&&bb.micWet&&P.micReverb&&P.micReverbCounter){bb.micWet.gain.value=smRms<P.micReverbCounterThreshold?0:(P.micReverbVol||0.6)*0.8;}tick++;if((tick&3)===1)updateRealMon();var tx=window.__yexLastTx||{code:'LOCAL',allow:true,col:'\x2394a3b8'};var isMin=!!(root&&root.classList.contains('ym-min'));if(isMin!==wasMin){wasMin=isMin;lastTxt='';lastPct=-9;}if(isMin){if(pDb){var pTxt=smRms<=-62?'-inf':smRms.toFixed(1);if(pTxt!==lastTxt){pDb.textContent=pTxt;lastTxt=pTxt;}}if(pDot){var dc=tx.code==='TX'?'\x2322c55e':(tx.code==='NO TX'&&smRms>-45?'\x23f59e0b':(tx.code==='MUTE'?'\x23f43f5e':(led&&led.style.background?led.style.background:'\x23e9b32b')));if(dc!==lastLed){pDot.style.background=dc;lastLed=dc;}}}else{var rTxt=smRms<=-62?'-inf':smRms.toFixed(1),kTxt=pkHold<=-62?'-inf':pkHold.toFixed(1);var txt=tx.code+'  '+rTxt+' dB  PK '+kTxt;var col='\x2394a3b8';if(tx.code==='MUTE'||tx.code==='SIN TX')col='\x23f43f5e';else if(tx.code==='NO TX'&&smRms>-45)col='\x23f59e0b';else if(pkHold>-0.8)col='\x23ef4444';else if(smRms>-14)col='\x23f59e0b';else if(smRms>-44)col='\x2322c55e';var pct=smRms<=-62?0:Math.max(0,Math.min(100,Math.round((smRms+60)/60*100)));var pkP=pkHold<=-62?0:Math.max(pct,Math.min(99,Math.round((pkHold+60)/60*100)));if(txt!==lastTxt){meter.textContent=txt;lastTxt=txt;}if(col!==lastCol){meter.style.color=col;meter.style.borderColor=col+'66';lastCol=col;}if(Math.abs(pct-lastPct)>=2||Math.abs(pkP-lastPkP)>=2){meter.style.background=pkP>pct+1?('linear-gradient(to right,'+col+'50 0\x25,'+col+'24 '+pct+'\x25,rgba(255,255,255,0.05) '+pct+'\x25,rgba(255,255,255,0.05) '+(pkP-1)+'\x25,'+col+'cc '+pkP+'\x25,rgba(255,255,255,0.05) '+(pkP+1)+'\x25,rgba(255,255,255,0.05) 100\x25)'):('linear-gradient(to right,'+col+'50 0\x25,'+col+'24 '+pct+'\x25,rgba(255,255,255,0.05) '+pct+'\x25,rgba(255,255,255,0.05) 100\x25)');lastPct=pct;lastPkP=pkP;}}if(tick>=24){tick=0;if(led){try{var nKey=NET.pcs.length+'|'+NET.patchedLocal+'|'+NET.patchedRemote;if(nKey!==lastNetKey||NET.status==='none'){refreshNetStatus();lastNetKey=nKey;}}catch(_){}var run=self.engineCtx&&self.engineCtx.state==='running';var bg=!run?'\x23e9b32b':(NET.status==='ok'?'\x232eb872':(NET.status==='bad'?'\x23dc143c':'\x23e9b32b'));if(led.style.background!==bg)led.style.background=bg;}}},120);};var onVis=function(){var v=document.getElementById('ym-bg-vid');if(!v||!v.src)return;if(document.hidden){try{v.pause();}catch(_){}}else{try{var cfg=JSON.parse(localStorage.getItem('yex_min_cfg_v5')||'{}');if(cfg.bgMode==='media'&&!cfg.bgPause)v.play().catch(function(){});}catch(_){}}};document.addEventListener('visibilitychange',onVis);var _oBld=C.build;C.build=function(stream){return _oBld.apply(this,arguments).then(function(st2){try{wireMaster();C.startMeter();}catch(e){yexErr('mBld',e);}return st2;});};var _oUpd=C.update;C.update=function(){_oUpd.call(this);try{syncReverbAndGraph();updateRealMon();}catch(_){}};var prevStop=window.__yexBgStop;window.__yexBgStop=function(){document.removeEventListener('visibilitychange',onVis);if(rvbTimer){clearTimeout(rvbTimer);rvbTimer=null;}var pc=document.getElementById('yex-perf-css');if(pc)pc.remove();window.__yexMasterInit=false;window.__yexTxWSHooked=false;window.__yexDiscordSpeaking=false;window.__yexSeenOp5=false;window.__yexSelfMuted=false;window.__yexInVoice=false;if(prevStop)try{prevStop();}catch(_){}};if(window.BienNodes){wireMaster();C.startMeter();}})();}catch(e){yexErr('masterFix',e);}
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
NET.pcs=NET.pcs.filter(function(p0){try{return p0&&!p0.__landerSelfLoopback&&p0.connectionState!=='closed'&&p0.connectionState!=='failed'&&p0.connectionState!=='disconnected'&&p0.signalingState!=='closed';}catch(_){return false;}});NET.pcs.push(pc);window.__yex_pcs=NET.pcs;window.__yexLatestPC=pc;window.__yexRegSwitchAt=Date.now();window.__yexVcSwitchAt=Date.now();if(typeof window.__landerCleanupPreviousVC==='function'){try{window.__landerCleanupPreviousVC(pc);}catch(_){}}var _yexSafeClean=function(deadPc){setTimeout(function(){try{if(deadPc&&window.__yexPendingOppTracks&&window.__yexPendingOppTracks.size){window.__yexPendingOppTracks.forEach(function(it,k){if(!it||!it.track||it.track.readyState==='ended'||it.pc===deadPc)window.__yexPendingOppTracks.delete(k);});}var rg=window.__yexEnemyRig;if(!rg||!rg.tracks)return;Object.keys(rg.tracks).forEach(function(k){var tk=rg.tracks[k];if(!tk)return;var dead=!tk.track||tk.track.readyState==='ended'||(deadPc&&tk._pc===deadPc)||(tk._pc&&(tk._pc.connectionState==='closed'||tk._pc.connectionState==='failed'||NET.pcs.indexOf(tk._pc)===-1));if(dead){try{if(tk.src)tk.src.disconnect();}catch(_){}try{if(tk.up)tk.up.disconnect();}catch(_){}try{if(tk.sp)tk.sp.disconnect();}catch(_){}try{if(tk.el){tk.el.pause();tk.el.srcObject=null;tk.el.remove();}}catch(_){}delete rg.tracks[k];}});}catch(_){}},220);};window.__yexPurgeDeadTracks=_yexSafeClean;_yexSafeClean(null);if(typeof pc.addTransceiver==='function'){var _origATr=pc.addTransceiver.bind(pc);pc.addTransceiver=function(trackOrKind){if(!window.__yex_killed&&C._dspEngaged&&trackOrKind&&typeof trackOrKind==='object'&&trackOrKind.kind==='audio'&&window.BienNodes&&window.BienNodes.dest){var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];if(ct&&ct.readyState==='live'){try{return _origATr.apply(pc,[ct].concat([].slice.call(arguments,1)));}catch(_){}}}return _origATr.apply(pc,arguments);};}pc.addEventListener('connectionstatechange',function(){var st=pc.connectionState;if(st==='closed'||st==='failed'||st==='disconnected'){window.__yexRegSwitchAt=Date.now();if(st!=='disconnected'){NET.pcs=NET.pcs.filter(function(p0){return p0!==pc;});_yexSafeClean(pc);}}else if(st==='connected'){if(window.__yexOnRegionPC&&!pc.__yexHealedConnected){pc.__yexHealedConnected=true;window.__yexOnRegionPC(pc);}}});pc.addEventListener('iceconnectionstatechange',function(){var ist=pc.iceConnectionState;if(ist==='failed'||ist==='closed'){NET.pcs=NET.pcs.filter(function(p0){return p0!==pc;});_yexSafeClean(pc);}});pc.addEventListener('track',function(ev){window.__yexLastTrackPc=pc;try{onIncomingTrack(ev);}finally{window.__yexLastTrackPc=null;}});
var origAddTrack=pc.addTrack.bind(pc);
pc.addTrack=function(track){
if(window.__yex_killed)return origAddTrack.apply(pc,arguments);
if(C._dspEngaged&&track&&track.kind==='audio'&&window.BienNodes&&window.BienNodes.dest){var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];if(ct&&ct.readyState==='live'){try{var exS=pc.getSenders&&pc.getSenders().find(function(s){return s.track===ct;});if(exS)return exS;return origAddTrack.apply(pc,[ct].concat([].slice.call(arguments,1)));}catch(e){}}}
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
if(C._dspEngaged&&window.BienNodes&&window.BienNodes.dest){
  var ct=(window.__yexGetLiveOutTrack&&window.__yexGetLiveOutTrack())||window.BienNodes.dest.stream.getAudioTracks()[0];
  if(ct&&ct.readyState==='live'){
    // v10.13 CRITICAL FIX FOR DISCORD MIC-DROPDOWN SLIDER KILLING AUDIO:
    // 1) If sender already holds our persistent live track `ct` and Discord calls replaceTrack(audioTrack),
    //    return Promise.resolve() immediately (prevents iOS WebKit Opus encoder stall on same-track replace!).
    // 2) If Discord transiently calls replaceTrack(null) while rebuilding its internal input-volume GainNode,
    //    keep `ct` attached so live VC audio NEVER drops (leaving VC closes the PeerConnection cleanly!).
    if(track&&track.kind==='audio'){
      ct.enabled=true;
      if(this.track===ct)return Promise.resolve();
      return origRT.call(this,ct);
    }
    if(track===null&&this.track===ct&&!window.__yexSelfMuted&&!P.micMutedManual){
      // v10.21 VC-SWITCH STABILITY FIX: Allow clean replaceTrack(null) during VC switch or on stale PCs!
      // Blocking replaceTrack(null) while switching VCs pinned the shared track across old & new PCs,
      // crashing iOS WebKit libwebrtc. Keep protection ONLY on the sole active connected PC during mic slider tweaks!
      var latestPc=window.__yexLatestPC;
      var inVcSwitch=(Date.now()-(window.__yexVcSwitchAt||0))<2600;
      var belongsToLatest=false;
      try{
        if(latestPc&&latestPc.connectionState==='connected'&&typeof latestPc.getSenders==='function'){
          belongsToLatest=latestPc.getSenders().indexOf(this)!==-1;
        }
      }catch(_){}
      if(!inVcSwitch&&belongsToLatest&&(typeof NET==='undefined'||!NET.pcs||NET.pcs.length<=1)){
        return Promise.resolve();
      }
      return origRT.call(this,null);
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
var rCfg=window.__landerAudioRouteConfig||{};var wantNativeBT=Boolean(rCfg.bluetoothConnected===true&&rCfg.inputRoute!=='bluetoothHFP'&&rCfg.outputRoute!=='speaker'&&rCfg.outputRoute!=='receiver');var curIsNativeBT=Boolean(C._rawStream&&C._rawStream.__landerIsNativeMicStream);
// v10.11 CRITICAL FIX: Reuse live processedStream in BOTH Zero-Worklet Pro Bus AND Full DSP modes!
// Previously gating on `wantDSP` skipped reuse in Pro Bus, so every Discord mic-dropdown / input-slider /
// VAD re-probe called C.build -> cleanupOldNodes() -> stopped the live WebRTC track & killed audio mid-VC!
if(C._dspEngaged&&wantNativeBT===curIsNativeBT){
  var rawLive=Boolean(C._rawStream&&(C._rawStream.__landerIsNativeMicStream||(C._rawStream.active&&C._rawStream.getAudioTracks&&C._rawStream.getAudioTracks().some(function(t){return t.readyState==='live';}))));
  var live=rawLive&&C.processedStream&&C.processedStream.active&&C.processedStream.getAudioTracks().some(function(t){return t.readyState==='live';})&&C.engineCtx&&C.engineCtx.state!=='closed';
  if(live){
    P.micMuted=false;C._lastMuteState=false;
    try{C.processedStream.getAudioTracks().forEach(function(t){t.enabled=true;});}catch(_){}
    if(C.engineCtx.state!=='running')C.engineCtx.resume().catch(function(){});
    try{C.update();}catch(_){}
    if(wantDSP&&C._isFastBus&&typeof C._upgradeFromFastBus==='function'){
      C._upgradeFromFastBus();
    }
    return Promise.resolve(C.processedStream);
  }
}
return nativeGUM(constraints).catch(function(){return nativeGUM({audio:true});}).then(function(raw){
  // v10.9: Always route through ultra-lean 4-node Fast-Bus (ZERO AudioWorklets, <1 MB RAM)
  // so 0%-200% Input Volume slider & Voice x10b gain/overdrive are 100% progressive and instant
  // in BOTH Discord Mic Test and live Voice Channels without mid-call replaceTrack races!
  return C.build(raw,wantDSP).then(function(proc){
    C.processedStream=proc;
    if(typeof window.__landerFinalizeAudioStream==='function'){try{window.__landerFinalizeAudioStream(proc,false);}catch(_){}}
    return proc;
  }).catch(function(e){
    yexErr('build',e);
    C._dspEngaged=false;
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
function updPnp(skipSync){if(typeof P!=='undefined'){P._pnpJson=pS.dirty?JSON.stringify(pS):'';}if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();var n=window.PaniNodes;if(!n||!n.router)return;var r=n.router,pl=pS.panLaw===-6?0.5:(pS.panLaw===-3?0.7071:1),inL=!!(pS.cL||pS.cCR),inR=!!(pS.cR||pS.cCR);if(!inL&&!inR){inL=true;inR=true;}var outL=!!(pS.oL||pS.oCR),outR=!!(pS.oR||pS.oCR);if(!outL&&!outR){outL=true;outR=true;}var aL=inL?(pS.iL?-1:1):0,aR=inR?(pS.iR?-1:1):0,mLL=0,mRL=0,mLR=0,mRR=0,forceM=!!(pS.m||window.__yexWiderMono||(typeof P!=='undefined'&&P.outputRouting==='Mono'));if(pS.cCR||forceM){var s1=inL?1:0,s2=inR?1:0,ns=(s1&&s2)?pl:1;mLL=s1*ns;mRL=s2*ns;mLR=s1*ns;mRR=s2*ns;if(pS.iL){mLL=-mLL;mRL=-mRL;}if(pS.iR){mLR=-mLR;mRR=-mRR;}if(pS.sw){var w1=mLL,w2=mRL;mLL=mLR;mRL=mRR;mLR=w1;mRR=w2;}}else{if(inL&&!inR){if(outL&&!outR){mLL=aL;}else if(!outL&&outR){mLR=aL;}else{mLL=aL;mLR=aL;}}else if(!inL&&inR){if(outL&&!outR){mRL=aR;}else if(!outL&&outR){mRR=aR;}else{mRL=aR;mRR=aR;}}else{mLL=aL;mRL=0;mLR=0;mRR=aR;if(pS.sw){var t1=mLL,t2=mRL;mLL=mLR;mRL=mRR;mLR=t1;mRR=t2;}}}if(pS.oCR&&!forceM){if(Math.abs((mLL+mRL)+(mLR+mRR))<0.01){mLL=pl;mRL=pl;mLR=pl;mRR=pl;}else{var sL=(mLL+mLR)*pl,sR=(mRL+mRR)*pl;mLL=sL;mRL=sR;mLR=sL;mRR=sR;}}else if(!pS.oCR){if(!outL){mLL=0;mRL=0;}if(!outR){mLR=0;mRR=0;}}if(Math.abs(mLL+mRL)<0.01&&Math.abs(mLR+mRR)<0.01){mLL=outL?1:0;mRR=outR?1:0;}window.__yexPnpSolo=(Math.abs(mLL)+Math.abs(mRL)<0.01)!==(Math.abs(mLR)+Math.abs(mRR)<0.01);var t0=(typeof C!=='undefined'&&C.engineCtx)?C.engineCtx.currentTime:0,sg=function(gn,v){try{gn.gain.cancelScheduledValues(t0);}catch(_){}gn.gain.value=v;};sg(r.gLL,mLL);sg(r.gRL,mRL);sg(r.gLR,mLR);sg(r.gRR,mRR);if(n.lofiFilter)n.lofiFilter.frequency.value=pS.lofi?2800:20000;if(window.__yexSyncAO)window.__yexSyncAO();}function pnpTog(id,key){var el=document.getElementById(id);if(!el)return;var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);pS[key]=pS[key]?0:1;pS.dirty=1;pnpRefresh();updPnp();}el.addEventListener('click',h);el.addEventListener('touchend',h,{passive:false});}function pnpRad(id,key,val){var el=document.getElementById(id);if(!el)return;var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);pS[key]=val;pS.dirty=1;pnpRefresh();updPnp();}el.addEventListener('click',h);el.addEventListener('touchend',h,{passive:false});}pnpTog('pnp-iL','iL');pnpTog('pnp-iR','iR');pnpTog('pnp-sw','sw');pnpTog('pnp-cL','cL');pnpTog('pnp-cLR','cCR');pnpTog('pnp-cR','cR');pnpTog('pnp-m','m');pnpTog('pnp-lofi','lofi');pnpTog('pnp-link','link');pnpTog('pnp-oL','oL');pnpTog('pnp-oLR','oCR');pnpTog('pnp-oR','oR');pnpRad('pnp-6','panLaw',-6);pnpRad('pnp-3','panLaw',-3);pnpRad('pnp-0','panLaw',0);document.getElementById('pnp-cls').onclick=function(){eP.classList.remove('on');setWinState('pnp',false);};pnpRefresh();var polS={mode:'off'};function updPol(skipSync){var m=polS.mode;if(typeof P!=='undefined'){P._polMode=String(m||'off');}if((m==='l'||m==='r')&&(typeof P!=='undefined'&&P.outputRouting==='Mono')){P.outputRouting='Stereo';var os=document.getElementById('outputRouting');if(os)os.value='Stereo';if(typeof C!=='undefined'&&window.BienNodes&&window.BienNodes.outRouter)C.applyOutputRouting('Stereo',window.BienNodes.outRouter);}if(!skipSync&&window.__landerScheduleStealthSync)window.__landerScheduleStealthSync();var gl=1,gr=1;if(m==='l'){gl=-1;}else if(m==='r'){gr=-1;}else if(m==='lr'){gl=-1;gr=-1;}var pn=window.PaniNodes&&window.PaniNodes.polarityNode;if(pn&&pn.port)pn.port.postMessage({gL:gl,gR:gr});ePol.querySelectorAll('.pbtn').forEach(function(b){var em=b.getAttribute('data-mode');if(em===m)b.classList.add('sel');else b.classList.remove('sel');});ePol.querySelectorAll('.pled').forEach(function(l){var el=l.getAttribute('data-led');if(el===m)l.classList.add('on');else l.classList.remove('on');});}ePol.querySelectorAll('.pbtn').forEach(function(b){var busy=0;function h(e){if(e&&e.cancelable)e.preventDefault();if(busy)return;busy=1;setTimeout(function(){busy=0;},180);if(window.__yexSetCounter&&typeof P!=='undefined'&&P.counterMode!=='OFF')window.__yexSetCounter('OFF',true);polS.mode=b.getAttribute('data-mode');updPol();}b.addEventListener('click',h);b.addEventListener('touchend',h,{passive:false});});document.getElementById('pol-cls').onclick=function(){ePol.classList.remove('on');setWinState('polarity',false);};updPol(true);
window.__yexSyncVstUIFromP=function(){try{if(typeof P!=='object'||!P)return;wS.amt=Math.max(0,Math.min(100,Number(P.micWider)||0));wS.mono=P._widerMono?1:0;var wmBtn=document.getElementById('w-mono');if(wmBtn)wmBtn.classList.toggle('on',!!wS.mono);updW(true);qS.ms=Math.max(-8,Math.min(8,Number(P.micQuickHaas)||0));qS.route=String(P._qhRoute||'L+R');eQ.querySelectorAll('.rb').forEach(function(x){x.classList.toggle('on',x.getAttribute('data-r')===qS.route);});updQ(true);if(P._pnpJson){try{var parsed=JSON.parse(P._pnpJson);if(parsed&&typeof parsed==='object'){Object.assign(pS,parsed);}}catch(_){}}else{Object.assign(pS,{iL:0,iR:0,sw:0,m:0,cL:1,cCR:0,cR:1,oL:1,oCR:0,oR:1,panLaw:-6,lofi:0,link:1,dirty:0});}pnpRefresh();polS.mode=String(P._polMode||'off');updPol(true);}catch(_){}};
window.__yexReapply=function(){try{updW(true);}catch(e){}try{applyQH(true);}catch(e){}try{if(pS.dirty)updPnp(true);}catch(e){}try{updPol(true);}catch(e){}};
})();
}else{
window.__yexReapply=function(){
  try{
    var ctx=window.DiscordContext||(C&&C.engineCtx);
    window.__yexWiderMono=!!(typeof P!=='undefined'&&P._widerMono);
    var isMono=!!(window.__yexWiderMono||(typeof P!=='undefined'&&P.outputRouting==='Mono'));
    var fx=window.BienNodes&&window.BienNodes.micStereoFX;
    if(fx){
      var wAmt=Math.max(0,Math.min(100,Number(P.micWider||0)))/100;
      if(isMono||wAmt<0.005){fx.wideL.gain.value=0;fx.wideR.gain.value=0;}
      else{
        if(fx.sDecorr){var dt=0.002+wAmt*0.018;if(ctx&&fx.sDecorr.delayTime.setTargetAtTime)fx.sDecorr.delayTime.setTargetAtTime(dt,ctx.currentTime,0.012);else fx.sDecorr.delayTime.value=dt;}
        fx.wideL.gain.value=wAmt*0.85;fx.wideR.gain.value=-wAmt*0.85;
      }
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

















/*__YEX_TM_MOD_S__*/try{(function __yexTM_BOOTSTRAP(){if(window.__yexTMInit)return;window.__yexTMInit=true;var DEF_P={useMichSet:false,modVol:100,powerModule:'OFF',eqProOn:true,studioFxOn:false,eqProHP:75,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0};Object.keys(DEF_P).forEach(function(k){if(P[k]===undefined)P[k]=DEF_P[k];});try{var _sv=JSON.parse(localStorage.getItem('yex_params_v1')||'{}');if(_sv&&typeof _sv==='object'){Object.keys(DEF_P).forEach(function(k){if(typeof _sv[k]===typeof DEF_P[k])P[k]=_sv[k];});P.modVol=Math.max(0,Math.min(100,Math.round(P.modVol)));}if(!localStorage.getItem('yex_v9_clean')){P.studioFxOn=false;localStorage.setItem('yex_v9_clean','1');}if(!localStorage.getItem('yex_v97_clean_pm')){P.powerModule='OFF';try{var _s97=JSON.parse(localStorage.getItem('yex_params_v1')||'{}');_s97.powerModule='OFF';localStorage.setItem('yex_params_v1',JSON.stringify(_s97));}catch(_){}localStorage.setItem('yex_v97_clean_pm','1');}}catch(_){}function WK_TM_DSP(){class TmDsp extends AudioWorkletProcessor{constructor(){super();this.sr=typeof sampleRate!=='undefined'?sampleRate:48000;this.kind=0;this.mode=0;this.tgtG=1;this.curG=1;this.limG=1;this.env=0;this.g=1;this.hold=0;this.dcXL=0;this.dcYL=0;this.dcXR=0;this.dcYR=0;this.recOn=false;this.rL=null;this.rR=null;this.rPos=0;this.pAtt=1-Math.exp(-1/(0.001*this.sr));this.pRel=1-Math.exp(-1/(0.150*this.sr));this.hMax=Math.round(0.030*this.sr);this.aAtt=1-Math.exp(-1/(0.001*this.sr));this.aRel=1-Math.exp(-1/(0.001*this.sr));this.lAtt=1-Math.exp(-1/(0.0002*this.sr));this.lRel=1-Math.exp(-1/(0.075*this.sr));this.port.onmessage=function(e){var d=e.data;if(!d)return;if(d.kind!==undefined)this.kind=d.kind|0;if(d.mode!==undefined)this.mode=d.mode|0;if(d.gain!==undefined)this.tgtG=Math.max(0,Math.min(30,Number(d.gain)||0));if(d.rec!==undefined){if(!d.rec&&this.recOn){if(this.rL&&this.rPos>0){this.port.postMessage({ch:1,l:this.rL.slice(0,this.rPos),r:this.rR.slice(0,this.rPos),end:1});this.rPos=0;}else{this.port.postMessage({end:1});}}this.recOn=!!d.rec;}}.bind(this);}ft(z){if(z>=3)return 1;var z2=z*z;return z*(27+z2)/(27+9*z2);}process(inp,out){var i=inp[0],o=out[0];if(!i||!i.length)return true;var iL=i[0],iR=i.length>1?i[1]:iL,oL=o[0],oR=o.length>1?o[1]:null;if(!iL||!oL)return true;var len=iL.length,kd=this.kind;if(kd===3){if(this.recOn){if(!this.rL){this.rL=new Float32Array(2048);this.rR=new Float32Array(2048);this.rPos=0;}var rL=this.rL,rR=this.rR,rp=this.rPos;for(var rk=0;rk<len;rk++){var rl=iL[rk];if(rl!==rl)rl=0;var rr=iR?iR[rk]:rl;if(rr!==rr)rr=0;rL[rp]=rl;rR[rp]=rr;rp++;if(rp>=2048){this.port.postMessage({ch:1,l:rL.slice(0),r:rR.slice(0)});rp=0;}}this.rPos=rp;}oL.fill(0);if(oR)oR.fill(0);return true;}if(kd===1){var env=this.env,g=this.g,h=this.hold,att=this.pAtt,rel=this.pRel,hMax=this.hMax,thr=0.03438,minG=0.000176;for(var k=0;k<len;k++){var sL=iL[k],sR=iR?iR[k]:sL;if(sL!==sL)sL=0;if(sR!==sR)sR=0;var aL=sL<0?-sL:sL,aR=sR<0?-sR:sR,pk=aL>aR?aL:aR;env+=(pk-env)*(pk>env?att:rel);var tgt=1;if(env>=thr){h=hMax;tgt=1;}else if(h>0){h--;tgt=1;}else{var r=env/thr,r2=r*r,r4=r2*r2,r9=r4*r4*r;tgt=r9<minG?minG:r9;}g+=(tgt-g)*(tgt>g?att:rel);oL[k]=sL*g;if(oR)oR[k]=sR*g;}this.env=env;this.g=g;this.hold=h;return true;}if(kd===2){var e2=this.env,aa=this.aAtt,ar=this.aRel,thr2=0.01,slp=0.100504,k4=2.828428;for(var k2=0;k2<len;k2++){var sL2=iL[k2],sR2=iR?iR[k2]:sL2;if(sL2!==sL2)sL2=0;if(sR2!==sR2)sR2=0;var aL2=sL2<0?-sL2:sL2,aR2=sR2<0?-sR2:sR2,pk2=aL2>aR2?aL2:aR2;e2+=(pk2-e2)*(pk2>e2?aa:ar);var g2=1;if(e2<0.05){var d=Math.log((e2+1e-7)/thr2),sd=0.5*(d-Math.sqrt(d*d+k4));g2=Math.exp(slp*sd);if(g2>1)g2=1;else if(g2<0.02)g2=0.02;}oL[k2]=sL2*g2;if(oR)oR[k2]=sR2*g2;}this.env=e2;return true;}var m=this.mode,tgtG=this.tgtG,curG=this.curG;if(m===0&&Math.abs(tgtG-1)<0.0005&&Math.abs(curG-1)<0.0005){this.curG=1;this.limG=1;oL.set(iL);if(oR)oR.set(iR?iR:iL);return true;}var limG=this.limG,lAtt=this.lAtt,lRel=this.lRel,dcXL=this.dcXL,dcYL=this.dcYL,dcXR=this.dcXR,dcYR=this.dcYR,clean=(m<=1),kn=(m===3)?0.88:0.85,ce=0.995,sp=ce-kn,ml=(m===3)?1.8:1.25;for(var k3=0;k3<len;k3++){curG+=(tgtG-curG)*0.008;var sL3=iL[k3];if(sL3!==sL3)sL3=0;var sR3=iR?iR[k3]:sL3;if(sR3!==sR3)sR3=0;var xL,xR;if(clean){xL=sL3*curG;xR=sR3*curG;var pL=xL<0?-xL:xL,pR=xR<0?-xR:xR,p=pL>pR?pL:pR;var lT=p>0.92?(0.92/p):1;limG+=(lT-limG)*(lT<limG?lAtt:lRel);xL*=limG;xR*=limG;var qL=xL<0?-xL:xL,qR=xR<0?-xR:xR,q=qL>qR?qL:qR;if(q>0.94){var sc=(0.94+0.045*this.ft((q-0.94)/0.045))/q;xL*=sc;xR*=sc;}}else{var dL=sL3-dcXL+0.997*dcYL;dcXL=sL3;dcYL=dL;var dR=sR3-dcXR+0.997*dcYR;dcXR=sR3;dcYR=dR;xL=dL*curG;xR=dR*curG;var bL=xL<0?-xL:xL,bR=xR<0?-xR:xR,p2=bL>bR?bL:bR;if(p2>kn){var po=kn+sp*this.ft(((p2-kn)/sp)*ml);if(po>ce)po=ce;var sc2=po/p2;xL*=sc2;xR*=sc2;}}oL[k3]=xL===xL?xL:0;if(oR)oR[k3]=xR===xR?xR:0;}this.curG=curG;this.limG=limG;this.dcXL=dcXL;this.dcYL=dcYL;this.dcXR=dcXR;this.dcYR=dcYR;return true;}}registerProcessor('tm-dsp',TmDsp);}function loadTMWLs(ctx){if(!ctx||!ctx.audioWorklet||C._tmWLCtx===ctx)return Promise.resolve();try{var src='('+WK_TM_DSP.toString()+')();';var du='data:application/javascript;base64,'+btoa(unescape(encodeURIComponent(src)));return ctx.audioWorklet.addModule(du).then(function(){C._tmWLCtx=ctx;}).catch(function(){var bl=new Blob([src],{type:'application/javascript'}),u=URL.createObjectURL(bl);return ctx.audioWorklet.addModule(u).then(function(){setTimeout(function(){try{URL.revokeObjectURL(u);}catch(_){}},5000);C._tmWLCtx=ctx;}).catch(function(){});});}catch(_){return Promise.resolve();}}var _oLW=C.loadWorklets;C.loadWorklets=function(ctx){return _oLW.call(this,ctx).then(function(){return loadTMWLs(ctx);});};function s2(n){if(n)try{n.channelCount=2;n.channelCountMode='explicit';n.channelInterpretation='speakers';}catch(_){}return n;}function mkBq(ctx,tp,f,g,q){var b=s2(ctx.createBiquadFilter());b.type=tp;b.frequency.value=f;if(g!==undefined)b.gain.value=g;if(q!==undefined)b.Q.value=q;return b;}function mkWider(ctx,amt){var inp=s2(ctx.createGain()),out=s2(ctx.createGain()),sp=ctx.createChannelSplitter(2),mg=ctx.createChannelMerger(2),sum=ctx.createGain();sum.gain.value=0.5;var hp=ctx.createBiquadFilter();hp.type='highpass';hp.frequency.value=150;hp.Q.value=0.7;var freqs=[220,680,1950,5200],aps=[],prev=hp;for(var i=0;i<freqs.length;i++){var ap=ctx.createBiquadFilter();ap.type='allpass';ap.frequency.value=freqs[i];ap.Q.value=0.72;prev.connect(ap);prev=ap;aps.push(ap);}var gL=ctx.createGain();gL.gain.value=amt;var gR=ctx.createGain();gR.gain.value=-amt;inp.connect(sp);sp.connect(mg,0,0);sp.connect(mg,1,1);sp.connect(sum,0);sp.connect(sum,1);sum.connect(hp);prev.connect(gL);prev.connect(gR);gL.connect(mg,0,0);gR.connect(mg,0,1);mg.connect(out);return{in:inp,out:out,all:[inp,out,sp,mg,sum,hp,gL,gR].concat(aps)};}function mkRvbSolo(ctx){var inp=s2(ctx.createGain()),out=s2(ctx.createGain()),dry=s2(ctx.createGain()),wet=s2(ctx.createGain()),hp=mkBq(ctx,'highpass',350,0,0.7),lp=mkBq(ctx,'lowpass',11000,0,0.7);dry.gain.value=0.965;wet.gain.value=0.035;var conv=ctx.createConvolver();conv.normalize=true;var sr=ctx.sampleRate||48000,len=Math.floor(sr*0.28),buf=ctx.createBuffer(2,len,sr);for(var ch=0;ch<2;ch++){var d=buf.getChannelData(ch),er=[0.006,0.011,0.017,0.024];for(var e=0;e<er.length;e++){var idx=Math.floor((er[e]+(ch?0.0012:0))*sr);if(idx<len)d[idx]+=(ch&&(e&1)?-0.45:0.45)*Math.exp(-e*0.35);}for(var i=0;i<len;i++){var t=i/len;d[i]+=(Math.random()*2-1)*Math.pow(1-t,3.4)*0.6;}}conv.buffer=buf;inp.connect(dry);dry.connect(out);inp.connect(hp);hp.connect(conv);conv.connect(lp);lp.connect(wet);wet.connect(out);return{in:inp,out:out,all:[inp,out,dry,wet,hp,lp,conv]};}function mkApoClip(ctx){var ws=s2(ctx.createWaveShaper()),n=1025,c=new Float32Array(n);for(var i=0;i<n;i++)c[i]=((i*2)/(n-1)-1)*0.992;ws.curve=c;ws.oversample='none';return ws;}function protectOutTrack(tr){if(!tr||tr.__yexStopSafe)return tr;tr.__yexStopSafe=true;try{Object.defineProperty(tr,'label',{configurable:true,get:function(){return 'Micrófono (Yeti X)';}});}catch(_){}try{tr.applyConstraints=function(){return Promise.resolve();};}catch(_){}try{var _oStop=tr.stop?tr.stop.bind(tr):null;tr.__yexRealStop=_oStop;tr.stop=function(){if(window.__yex_killed||C._allowMasterStop){if(_oStop)return _oStop();}};}catch(_){}return tr;}function bindOutTrackMute(tr){if(!tr||tr.__yexHooked)return;try{tr.__yexHooked=true;var _e=tr.enabled;Object.defineProperty(tr,'enabled',{configurable:true,get:function(){return _e;},set:function(v){_e=v;try{if(v===false&&(Date.now()-(window.__yexRegSwitchAt||0)<2500)&&!window.__yexSelfMuted){_e=true;return;}C.handleMute(v===false);}catch(_){}}});}catch(_){}}function getLiveOutTrack(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed')return null;if(C._masterDest&&C._masterDest.stream){var mtr=C._masterDest.stream.getAudioTracks()[0];if(mtr&&mtr.readyState==='live'){protectOutTrack(mtr);return mtr;}}var tr=b.dest&&b.dest.stream&&b.dest.stream.getAudioTracks()[0];if(tr&&tr.readyState==='live'){protectOutTrack(tr);return tr;}try{var tap=b._finalTap||C._postAtten||C._force2chNode||C.finalGain;if(!tap)return null;var oldD=b.dest;var nd=ctx.createMediaStreamDestination();try{nd.channelCount=2;nd.channelCountMode='explicit';nd.channelInterpretation='speakers';}catch(_){}if(oldD)try{tap.disconnect(oldD);}catch(_){}tap.connect(nd);b.dest=nd;C.processedStream=nd.stream;var nt=nd.stream.getAudioTracks()[0];if(nt){C._outTrack=nt;protectOutTrack(nt);bindOutTrackMute(nt);}return nt||null;}catch(_){return null;}}window.__yexGetLiveOutTrack=getLiveOutTrack;function pruneDeadPCs(){if(typeof NET==='undefined'||!NET.pcs)return;NET.pcs=NET.pcs.filter(function(pc){try{return pc&&pc.connectionState!=='closed'&&pc.connectionState!=='failed'&&pc.signalingState!=='closed';}catch(_){return false;}});}function reacquireRawMic(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed'||!b.micSourceGain||!window.__yex_nativeGUM||C._reacRaw)return;var now=Date.now();if(now-(C._lastReacRaw||0)<3000)return;C._reacRaw=true;C._lastReacRaw=now;window.__yex_nativeGUM({audio:{echoCancellation:false,noiseSuppression:false,autoGainControl:false,channelCount:2}}).then(function(raw){C._reacRaw=false;if(window.__yex_killed||!window.BienNodes||!C.engineCtx||C.engineCtx.state==='closed')return;var ns=C.engineCtx.createMediaStreamSource(raw);try{if(window.BienNodes.source)window.BienNodes.source.disconnect();}catch(_){}ns.connect(window.BienNodes.micSourceGain);window.BienNodes.source=ns;C._rawStream=raw;C._rawTrack=raw.getAudioTracks()[0]||null;}).catch(function(){C._reacRaw=false;});}function healRegion(targetPc){if(window.__yex_killed)return;var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||ctx.state==='closed')return;if(ctx.state!=='running')ctx.resume().catch(function(){});if(C._rawTrack&&C._rawTrack.readyState==='ended')reacquireRawMic();var liveTr=getLiveOutTrack();if(!liveTr)return;if(!window.__yexSelfMuted&&!P.micMutedManual&&P.micMuted){P.micMuted=false;C._lastMuteState=false;try{liveTr.enabled=true;}catch(_){}C.update();}pruneDeadPCs();var pc=targetPc||window.__yexLatestPC;if(!pc||pc.connectionState!=='connected'||pc.signalingState==='closed')return;var now=Date.now();if(pc.__yexLastHealAt&&(now-pc.__yexLastHealAt)<2000)return;pc.__yexLastHealAt=now;var fnRT=window.__yexOrigRT||(window.RTCRtpSender&&window.RTCRtpSender.prototype.replaceTrack);var br=Math.max(384000,P.bitrate||384000);try{var sns=pc.getSenders?pc.getSenders():[];for(var j=0;j<sns.length;j++){var sn=sns[j],st=sn&&sn.track;if(!st||st.kind!=='audio')continue;if(fnRT&&(st!==liveTr||st.readyState!=='live')){try{fnRT.call(sn,liveTr).catch(function(){});}catch(_){}}try{if(sn.__yexAppliedBr!==br&&sn.getParameters&&sn.setParameters){var pr=sn.getParameters();if(pr&&pr.encodings&&pr.encodings.length){var enc=pr.encodings[0];if(enc.maxBitrate!==br||enc.priority!=='high'){enc.maxBitrate=br;enc.priority='high';enc.networkPriority='high';sn.__yexAppliedBr=br;sn.setParameters(pr).catch(function(){sn.__yexAppliedBr=0;});}else{sn.__yexAppliedBr=br;}}}}catch(_){}}}catch(_){}if(window.__yexPurgeDeadTracks)window.__yexPurgeDeadTracks(null);}function stopRegWatch(){if(window.__yexRegWatch){clearInterval(window.__yexRegWatch);window.__yexRegWatch=null;}}function startRegWatch(){stopRegWatch();}window.__yexHealRegion=healRegion;window.__yexOnRegionPC=function(pc){healRegion(pc);startRegWatch();};function ensureStudioFx(b,ctx){var tm=b._tm;if(tm.stFx)return tm.stFx;var reg=function(x){if(x)tm.all.push(x);return x;};var inp=reg(s2(ctx.createGain()));inp.gain.value=1;var wrm=reg(mkBq(ctx,'lowshelf',125,1.4,0.6));var box=reg(mkBq(ctx,'peaking',360,-1.6,1.3));var slk=reg(mkBq(ctx,'highshelf',11000,2.4,0.6));var dry=reg(s2(ctx.createGain()));dry.gain.value=0.76;var wet=reg(s2(ctx.createGain()));wet.gain.value=0.24;var sat=reg(s2(ctx.createWaveShaper()));var cv=new Float32Array(1025);for(var i=0;i<1025;i++){var x=(i*2)/1024-1;cv[i]=Math.tanh((x+0.085*x*x)*1.12)/1.12;}sat.curve=cv;sat.oversample='none';var shp=reg(mkBq(ctx,'highpass',180,0,0.7));var mix=reg(s2(ctx.createGain()));mix.gain.value=1;var cmp=reg(s2(ctx.createDynamicsCompressor()));cmp.threshold.value=-19;cmp.knee.value=18;cmp.ratio.value=2.5;cmp.attack.value=0.012;cmp.release.value=0.14;var out=reg(s2(ctx.createGain()));out.gain.value=1.22;inp.connect(wrm);wrm.connect(box);box.connect(slk);slk.connect(dry);dry.connect(mix);slk.connect(sat);sat.connect(shp);shp.connect(wet);wet.connect(mix);mix.connect(cmp);cmp.connect(out);tm.stFx={in:inp,out:out};return tm.stFx;}function ensureTalk(b,ctx){var tm=b._tm;if(tm.talk)return tm.talk;var reg=function(x){if(x)tm.all.push(x);return x;};var tIn=reg(s2(ctx.createGain()));tIn.gain.value=1;var tProG=reg(C.createNode(ctx,'tm-dsp'));if(tProG.port)try{tProG.port.postMessage({kind:1});}catch(_){}var tQ3Lo=reg(mkBq(ctx,'lowshelf',165,5.6,0.707));var tQ3Hi=reg(mkBq(ctx,'highshelf',175,-5.8,0.707));var tQ3Gr=reg(mkBq(ctx,'peaking',7800,7.0,0.72));var tAtk=reg(C.createNode(ctx,'tm-dsp'));if(tAtk.port)try{tAtk.port.postMessage({kind:2});}catch(_){}var tBqL=reg(mkBq(ctx,'lowshelf',100,3.5,0.5));var tBqM=reg(mkBq(ctx,'peaking',1000,-7.0,0.55));var tBqH=reg(mkBq(ctx,'highshelf',10000,5.5,0.5));var tWid=mkWider(ctx,0.062);tWid.all.forEach(reg);var tRvb=mkRvbSolo(ctx);tRvb.all.forEach(reg);var tOut=reg(s2(ctx.createGain()));tOut.gain.value=1.0;tIn.connect(tProG);tProG.connect(tQ3Lo);tQ3Lo.connect(tQ3Hi);tQ3Hi.connect(tQ3Gr);tQ3Gr.connect(tAtk);tAtk.connect(tBqL);tBqL.connect(tBqM);tBqM.connect(tBqH);tBqH.connect(tWid.in);tWid.out.connect(tRvb.in);tRvb.out.connect(tOut);tm.talk={in:tIn,out:tOut};return tm.talk;}function ensureMich(b,ctx){var tm=b._tm;if(tm.mich)return tm.mich;var reg=function(x){if(x)tm.all.push(x);return x;};var mIn=reg(s2(ctx.createGain()));mIn.gain.value=1;var mSub=reg(mkBq(ctx,'highpass',45,0,0.707));var mQ4=reg(mkBq(ctx,'peaking',170.1,-5.85,1.0));var mWid=mkWider(ctx,0.24);mWid.all.forEach(reg);var mQ3a1=reg(mkBq(ctx,'peaking',5540.7,3.02,1.0));var mQ3a2=reg(mkBq(ctx,'peaking',477.0,-1.14,1.0));var mQ3a3=reg(mkBq(ctx,'peaking',1831.6,4.33,1.0));var mLdL=reg(mkBq(ctx,'lowshelf',65,7.5,0.55));var mLdH=reg(mkBq(ctx,'highshelf',10000,3.8,0.65));var mLdAtt=reg(s2(ctx.createGain()));mLdAtt.gain.value=0.42;var mPre1=reg(s2(ctx.createGain()));mPre1.gain.value=10;var mQ3b1L=reg(mkBq(ctx,'lowshelf',2895.7,-3.245,0.308));var mQ3b1H=reg(mkBq(ctx,'highshelf',2895.7,3.245,0.308));var mQ3b2=reg(mkBq(ctx,'peaking',127.8,-7.405,2.02));var mQ3b3=reg(mkBq(ctx,'highshelf',1200,-2.0,0.32));var mPre2=reg(s2(ctx.createGain()));mPre2.gain.value=10;var mQ3c1=reg(mkBq(ctx,'peaking',42.65,3.347,0.316));var mQ3c2=reg(mkBq(ctx,'peaking',611.25,1.878,0.472));var mQ3c3=reg(mkBq(ctx,'peaking',2323.2,-3.673,0.123));var mDc=reg(mkBq(ctx,'highpass',20,0,0.707));var mClip=reg(mkApoClip(ctx));var mOut=reg(s2(ctx.createGain()));mOut.gain.value=1;mIn.connect(mSub);mSub.connect(mQ4);mQ4.connect(mWid.in);mWid.out.connect(mQ3a1);mQ3a1.connect(mQ3a2);mQ3a2.connect(mQ3a3);mQ3a3.connect(mLdL);mLdL.connect(mLdH);mLdH.connect(mLdAtt);mLdAtt.connect(mPre1);mPre1.connect(mQ3b1L);mQ3b1L.connect(mQ3b1H);mQ3b1H.connect(mQ3b2);mQ3b2.connect(mQ3b3);mQ3b3.connect(mPre2);mPre2.connect(mQ3c1);mQ3c1.connect(mQ3c2);mQ3c2.connect(mQ3c3);mQ3c3.connect(mDc);mDc.connect(mClip);mClip.connect(mOut);tm.mich={in:mIn,pre2:mPre2,out:mOut};return tm.mich;}function wireTM(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus||!b.micRouter||!b.micRouter.out||!b.preamp||!C.preStereoBoost)return;if(ctx.audioWorklet&&C._fullBuiltWithWorklets&&C._tmWLCtx!==ctx){loadTMWLs(ctx).then(function(){wireTM();syncTM();});return;}if(b._tmWired)return;b._tmWired=true;var all=[],reg=function(x){if(x)all.push(x);return x;};var stockIn=reg(s2(ctx.createGain()));stockIn.gain.value=1;try{b.micRouter.out.disconnect(b.preamp);}catch(_){}b.micRouter.out.connect(stockIn);stockIn.connect(b.preamp);var eqIn=reg(s2(ctx.createGain()));eqIn.gain.value=1;var fHP=reg(mkBq(ctx,'highpass',20,0,0.707));var fSub=reg(mkBq(ctx,'lowshelf',85,0,0.65));var fBody=reg(mkBq(ctx,'peaking',200,0,1.1));var fMud=reg(mkBq(ctx,'peaking',480,0,1.4));var fMid=reg(mkBq(ctx,'peaking',1400,0,1.0));var fPres=reg(mkBq(ctx,'peaking',3200,0,0.95));var fDeEss=reg(mkBq(ctx,'peaking',6800,0,2.4));var fAir=reg(mkBq(ctx,'highshelf',11500,0,0.65));var eqOut=reg(s2(ctx.createGain()));eqOut.gain.value=1;eqIn.connect(fHP);fHP.connect(fSub);fSub.connect(fBody);fBody.connect(fMud);fMud.connect(fMid);fMid.connect(fPres);fPres.connect(fDeEss);fDeEss.connect(fAir);fAir.connect(eqOut);if(b.krystalWMix&&b.krystalWDry){try{b.krystalWMix.disconnect();}catch(_){}try{b.krystalWDry.disconnect();}catch(_){}b.krystalWMix.connect(eqIn);b.krystalWDry.connect(eqIn);}eqOut.connect(C.preStereoBoost);var pmNode=reg(C._fullBuiltWithWorklets?C.createNode(ctx,'tm-dsp'):s2(ctx.createGain()));if(pmNode.port)try{pmNode.port.postMessage({kind:0,mode:0,gain:1});}catch(_){}else if(pmNode.gain){pmNode.gain.value=1;}if(C.stereoMaxNode&&C._force2chNode){try{C.stereoMaxNode.disconnect(C._force2chNode);}catch(_){}C.stereoMaxNode.connect(pmNode);pmNode.connect(C._force2chNode);}b._tm={stockIn:stockIn,eqIn:eqIn,eqOut:eqOut,eqTail:fAir,eq:{hp:fHP,sub:fSub,body:fBody,mud:fMud,mid:fMid,pres:fPres,deess:fDeEss,air:fAir},stFx:null,stOn:false,talk:null,mich:null,route:'stock',pmNode:pmNode,_lastPm:-1,_lastG:-1,all:all};}function getModInfo(){var mv=Math.max(0,Math.min(100,Math.round(P.modVol!==undefined?P.modVol:100)));var pm=P.powerModule||'OFF';var pmIdx=pm==='x2'?1:(pm==='x10'?2:(pm==='x24'?3:0));var mult=pmIdx===1?2:(pmIdx===2?10:(pmIdx===3?24:1));return{mv:mv,pm:pm,pmIdx:pmIdx,mult:mult,eff:(mv/100)*mult};}function setRoute(b,ctx,tgt){var tm=b._tm;if(!tm||tm.route===tgt)return;if(tm.route==='stock'){try{b.micRouter.out.disconnect(tm.stockIn);}catch(_){}}else if(tm.route==='talk'&&tm.talk){try{b.micRouter.out.disconnect(tm.talk.in);}catch(_){}try{tm.talk.out.disconnect(tm.eqIn);}catch(_){}}else if(tm.route==='mich'&&tm.mich){try{b.micRouter.out.disconnect(tm.mich.in);}catch(_){}try{tm.mich.out.disconnect(tm.eqIn);}catch(_){}}if(tgt==='stock'){b.micRouter.out.connect(tm.stockIn);}else if(tgt==='talk'){var tk=ensureTalk(b,ctx);b.micRouter.out.connect(tk.in);tk.out.connect(tm.eqIn);}else if(tgt==='mich'){var mc=ensureMich(b,ctx);b.micRouter.out.connect(mc.in);mc.out.connect(tm.eqIn);}tm.route=tgt;}function setStRoute(b,ctx,wantOn){var tm=b._tm;if(!tm||tm.stOn===wantOn)return;if(wantOn){var sf=ensureStudioFx(b,ctx);try{tm.eqTail.disconnect(tm.eqOut);}catch(_){}tm.eqTail.connect(sf.in);sf.out.connect(tm.eqOut);}else if(tm.stFx){try{tm.eqTail.disconnect(tm.stFx.in);}catch(_){}try{tm.stFx.out.disconnect(tm.eqOut);}catch(_){}tm.eqTail.connect(tm.eqOut);}tm.stOn=wantOn;}function syncTM(){var b=window.BienNodes,ctx=C&&C.engineCtx;if(!b||!ctx||b._isFastBus||C._isFastBus)return;if(!b._tmWired)wireTM();var tm=b._tm;if(!tm)return;var t0=ctx.currentTime,sp=function(pr,v){if(!pr)return;try{pr.cancelScheduledValues(t0);pr.setTargetAtTime(v,t0,0.015);}catch(_){pr.value=v;}};var isT=!!P.preset2Active,isM=!!P.useMichSet&&!isT,gDb=P.gain||0,mi=getModInfo();setRoute(b,ctx,isT?'talk':(isM?'mich':'stock'));var eqOn=!!P.eqProOn;var anyEq=eqOn&&(P.eqProSub||P.eqProBody||P.eqProMud||P.eqProMid||P.eqProPres||P.eqProDeEss||P.eqProAir);var hpHz=(eqOn&&((!isT&&!isM)||anyEq||(P.eqProHP&&P.eqProHP!==75)))?Math.max(20,Math.min(250,P.eqProHP||75)):20;if(P.preset1Active&&hpHz<188)hpHz=188;sp(tm.eq.hp.frequency,hpHz);sp(tm.eq.sub.gain,eqOn?(P.eqProSub||0):0);sp(tm.eq.body.gain,eqOn?(P.eqProBody||0):0);sp(tm.eq.mud.gain,eqOn?(P.eqProMud||0):0);sp(tm.eq.mid.gain,eqOn?(P.eqProMid||0):0);sp(tm.eq.pres.gain,eqOn?(P.eqProPres||0):0);sp(tm.eq.deess.gain,eqOn?(P.eqProDeEss||0):0);sp(tm.eq.air.gain,eqOn?(P.eqProAir||0):0);setStRoute(b,ctx,!!P.studioFxOn);if(eqOn&&!isT&&!isM&&!P.useBlazin&&!P.micYetiClassic){if(b.eq1)sp(b.eq1.gain,0);if(b.eq2)sp(b.eq2.gain,0);if(b.eq3)sp(b.eq3.gain,0);if(b.eq5)sp(b.eq5.gain,0);if(b.bassShelf)sp(b.bassShelf.gain,0);if(b.trebleShelf)sp(b.trebleShelf.gain,0);}if(isT&&tm.talk){sp(tm.talk.in.gain,Math.pow(10,Math.max(-24,Math.min(20,gDb))/20));if(b.n_mic_gain)sp(b.n_mic_gain.gain,1);if(C.masterMakeup)sp(C.masterMakeup.gain,1.0);}else if(isM&&tm.mich){sp(tm.mich.pre2.gain,10*Math.pow(10,Math.max(-30,Math.min(24,gDb))/20));if(b.n_mic_gain)sp(b.n_mic_gain.gain,1);if(C.masterMakeup)sp(C.masterMakeup.gain,1.0);}else{if((mi.pmIdx>0||mi.mv!==100)&&C.masterMakeup)sp(C.masterMakeup.gain,1.4);}if(tm.pmNode&&(tm._lastPm!==mi.pmIdx||Math.abs(tm._lastG-mi.eff)>0.0005)){tm._lastPm=mi.pmIdx;tm._lastG=mi.eff;if(tm.pmNode.port){try{tm.pmNode.port.postMessage({kind:0,mode:mi.pmIdx,gain:mi.eff});}catch(_){}}else if(tm.pmNode.gain){sp(tm.pmNode.gain,Math.max(0,Math.min(24,mi.eff)));}}if(C.masterLimiter){if(isT||isM||mi.pmIdx>0||mi.mv!==100){C.masterLimiter.threshold.value=0;C.masterLimiter.ratio.value=1;C.masterLimiter.knee.value=0;}}}if(typeof window.__yexSyncAO==='function'&&!window.__yexSyncAOTM){var _oSAO=window.__yexSyncAO;window.__yexSyncAOTM=true;window.__yexSyncAO=function(){_oSAO();var mi=getModInfo();if((P.preset2Active||P.useMichSet||mi.pmIdx>0||mi.mv!==100)&&C.masterLimiter){C.masterLimiter.threshold.value=0;C.masterLimiter.ratio.value=1;C.masterLimiter.knee.value=0;}};}function eqMagDb(tp,f0,gDb,Q,f){if(tp!=='highpass'&&Math.abs(gDb)<0.01)return 0;var w0=6.2831853*f0/48000,cw0=Math.cos(w0),sw0=Math.sin(w0),b0,b1,b2,a0,a1,a2,al,A,t;if(tp==='highpass'){al=sw0/(2*Q);b0=(1+cw0)*0.5;b1=-(1+cw0);b2=b0;a0=1+al;a1=-2*cw0;a2=1-al;}else if(tp==='peaking'){A=Math.pow(10,gDb/40);al=sw0/(2*Q);b0=1+al*A;b1=-2*cw0;b2=1-al*A;a0=1+al/A;a1=-2*cw0;a2=1-al/A;}else if(tp==='lowshelf'){A=Math.pow(10,gDb/40);al=sw0*0.70710678;t=2*Math.sqrt(A)*al;b0=A*((A+1)-(A-1)*cw0+t);b1=2*A*((A-1)-(A+1)*cw0);b2=A*((A+1)-(A-1)*cw0-t);a0=(A+1)+(A-1)*cw0+t;a1=-2*((A-1)+(A+1)*cw0);a2=(A+1)+(A-1)*cw0-t;}else{A=Math.pow(10,gDb/40);al=sw0*0.70710678;t=2*Math.sqrt(A)*al;b0=A*((A+1)+(A-1)*cw0+t);b1=-2*A*((A-1)+(A+1)*cw0);b2=A*((A+1)+(A-1)*cw0-t);a0=(A+1)-(A-1)*cw0+t;a1=2*((A-1)-(A+1)*cw0);a2=(A+1)-(A-1)*cw0-t;}var w=6.2831853*f/48000,c1=Math.cos(w),sn1=Math.sin(w),c2=2*c1*c1-1,sn2=2*sn1*c1;var nr=b0+b1*c1+b2*c2,ni=-(b1*sn1+b2*sn2),dr=a0+a1*c1+a2*c2,di=-(a1*sn1+a2*sn2);return 10*Math.log10((nr*nr+ni*ni+1e-18)/(dr*dr+di*di+1e-18));}var EQ_BANDS=[{k:'eqProSub',lbl:'Bajos 85Hz',tp:'lowshelf',f:85,q:0.65,min:-12,max:12,col:'rgb(244,63,94)'},{k:'eqProBody',lbl:'Body 200Hz',tp:'peaking',f:200,q:1.1,min:-12,max:12,col:'rgb(251,146,60)'},{k:'eqProMud',lbl:'Mud 480Hz',tp:'peaking',f:480,q:1.4,min:-12,max:12,col:'rgb(250,204,21)'},{k:'eqProMid',lbl:'Medios 1.4k',tp:'peaking',f:1400,q:1.0,min:-12,max:12,col:'rgb(52,211,153)'},{k:'eqProPres',lbl:'Pres 3.2k',tp:'peaking',f:3200,q:0.95,min:-12,max:12,col:'rgb(56,189,248)'},{k:'eqProDeEss',lbl:'De-Ess 6.8k',tp:'peaking',f:6800,q:2.4,min:-12,max:6,col:'rgb(167,139,250)'},{k:'eqProAir',lbl:'Aire 11.5k',tp:'highshelf',f:11500,q:0.65,min:-12,max:12,col:'rgb(244,114,182)'}];var EQ_PRE={flat:{eqProHP:20,eqProSub:0,eqProBody:0,eqProMud:0,eqProMid:0,eqProPres:0,eqProDeEss:0,eqProAir:0,studioFxOn:false},radio:{eqProHP:75,eqProSub:2.0,eqProBody:1.5,eqProMud:-3.2,eqProMid:0.8,eqProPres:2.8,eqProDeEss:-2.0,eqProAir:3.5,studioFxOn:true},clara:{eqProHP:85,eqProSub:-1.0,eqProBody:0.5,eqProMud:-3.5,eqProMid:1.5,eqProPres:3.8,eqProDeEss:-2.5,eqProAir:4.0,studioFxOn:true},grave:{eqProHP:55,eqProSub:3.8,eqProBody:2.4,eqProMud:-2.8,eqProMid:-0.5,eqProPres:2.0,eqProDeEss:-1.5,eqProAir:2.2,studioFxOn:true},bardo:{eqProHP:125,eqProSub:-2.5,eqProBody:-1.0,eqProMud:-4.5,eqProMid:2.5,eqProPres:5.5,eqProDeEss:-1.0,eqProAir:3.0}};function drawEqCvs(){var cvs=document.getElementById('yeq-cvs');if(!cvs)return;var dpr=Math.min(2,window.devicePixelRatio||1),W=cvs.clientWidth||260,H=cvs.clientHeight||106;if(cvs.width!==Math.round(W*dpr)||cvs.height!==Math.round(H*dpr)){cvs.width=Math.round(W*dpr);cvs.height=Math.round(H*dpr);}var cx=cvs.getContext('2d');if(!cx)return;cx.setTransform(dpr,0,0,dpr,0,0);cx.clearRect(0,0,W,H);var fMin=30,fMax=18000,lDen=Math.log(fMax/fMin);var xOf=function(f){return(Math.log(Math.max(fMin,Math.min(fMax,f))/fMin)/lDen)*W;};var yOf=function(db){return H*0.5-(Math.max(-15,Math.min(15,db))/15)*(H*0.42);};cx.strokeStyle='rgba(255,255,255,0.07)';cx.lineWidth=1;[100,300,1000,3000,8000,16000].forEach(function(fr){var x=xOf(fr);cx.beginPath();cx.moveTo(x,0);cx.lineTo(x,H);cx.stroke();});[-12,-6,0,6,12].forEach(function(db){var y=yOf(db);cx.strokeStyle=db===0?'rgba(255,255,255,0.20)':'rgba(255,255,255,0.06)';cx.beginPath();cx.moveTo(0,y);cx.lineTo(W,y);cx.stroke();});cx.fillStyle='rgba(255,255,255,0.38)';cx.font='700 8px -apple-system,sans-serif';cx.textAlign='center';[['100',100],['300',300],['1k',1000],['3k',3000],['8k',8000],['16k',16000]].forEach(function(it){cx.fillText(it[0],xOf(it[1]),H-3);});var on=!!P.eqProOn,stOn=!!P.studioFxOn,hpHz=on?Math.max(20,Math.min(250,P.eqProHP||75)):20;if(P.preset1Active&&hpHz<188)hpHz=188;var evalDb=function(f,incSt){var db=0;if(on){if(hpHz>21)db+=eqMagDb('highpass',hpHz,0,0.707,f);for(var j=0;j<EQ_BANDS.length;j++){var bd=EQ_BANDS[j];db+=eqMagDb(bd.tp,bd.f,P[bd.k]||0,bd.q,f);}}if(incSt&&stOn){db+=eqMagDb('lowshelf',125,1.4,0.6,f)+eqMagDb('peaking',360,-1.6,1.3,f)+eqMagDb('highshelf',11000,2.4,0.6,f);}return db;};var N=76;if(stOn){cx.save();cx.setLineDash([3,3]);cx.strokeStyle='rgba(251,191,36,0.65)';cx.lineWidth=1.2;cx.beginPath();for(var s=0;s<=N;s++){var sf=fMin*Math.pow(fMax/fMin,s/N),sx=(s/N)*W,sy=yOf(evalDb(sf,true));if(s===0)cx.moveTo(sx,sy);else cx.lineTo(sx,sy);}cx.stroke();cx.restore();}var pts=[];for(var i=0;i<=N;i++){var fr2=fMin*Math.pow(fMax/fMin,i/N);pts.push([(i/N)*W,yOf(evalDb(fr2,false))]);}var grd=cx.createLinearGradient(0,0,0,H);grd.addColorStop(0,on?'rgba(56,189,248,0.28)':'rgba(148,163,184,0.12)');grd.addColorStop(0.5,'rgba(56,189,248,0.03)');grd.addColorStop(1,on?'rgba(244,63,94,0.22)':'rgba(148,163,184,0.08)');cx.beginPath();cx.moveTo(0,yOf(0));for(var p=0;p<pts.length;p++)cx.lineTo(pts[p][0],pts[p][1]);cx.lineTo(W,yOf(0));cx.closePath();cx.fillStyle=grd;cx.fill();cx.strokeStyle=on?'rgb(56,189,248)':'rgba(148,163,184,0.45)';cx.lineWidth=2;cx.beginPath();for(var p2=0;p2<pts.length;p2++){if(p2===0)cx.moveTo(pts[p2][0],pts[p2][1]);else cx.lineTo(pts[p2][0],pts[p2][1]);}cx.stroke();if(on){for(var b=0;b<EQ_BANDS.length;b++){var bd2=EQ_BANDS[b],gv=P[bd2.k]||0,bx=xOf(bd2.f),by=yOf(evalDb(bd2.f,false));cx.fillStyle=bd2.col;cx.globalAlpha=Math.abs(gv)>0.05?0.95:0.45;cx.beginPath();cx.arc(bx,by,Math.abs(gv)>0.05?3.6:2.3,0,6.2832);cx.fill();}cx.globalAlpha=1;}}var _oLoadMp3=C.loadMp3;C.loadMp3=function(file){if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}this._recBuf=null;return _oLoadMp3.call(this,file);};var _oPlayMp3=C.playMp3;C.playMp3=function(){if(this._recBuf&&this.engineCtx){var self=this;var rp=this.engineCtx.state!=='running'?this.engineCtx.resume().catch(function(){}):Promise.resolve();return rp.then(function(){if(self._mp3Audio)try{self._mp3Audio.pause();}catch(_){}if(self._recSrc){try{self._recSrc.stop();self._recSrc.disconnect();}catch(_){}self._recSrc=null;}self._swapActive=false;var src=self.engineCtx.createBufferSource();src.buffer=self._recBuf;src.loop=true;src.connect(self.mp3InputNode);src.start(0);self._recSrc=src;self.isMp3Playing=true;if(self._mp3Audio2&&self._mp3Audio2.src&&self._mp3Audio2.paused){try{self._mp3Audio2.currentTime=0;self._mp3Audio2.volume=1;Promise.resolve(self._mp3Audio2.play()).then(function(){self.isMp3Playing2=true;self.update();}).catch(function(){});}catch(_){}}self.update();});}if(this._mp3Audio)this._mp3Audio._unlocked=true;return _oPlayMp3.call(this);};var _oStopMp3=C.stopMp3;C.stopMp3=function(){if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}return _oStopMp3.call(this);};function syncUI(skipSl){var b2=document.getElementById('btnPreset2');if(b2){b2.textContent='Talk (APO)';b2.classList.toggle('gx-on',!!P.preset2Active);b2.style.background='';}var bm=document.getElementById('btnMichSet');if(bm){bm.classList.toggle('gx-on',!!P.useMichSet);bm.style.background='';}var cm=document.getElementById('useMichSet');if(cm)cm.checked=!!P.useMichSet;var mi=getModInfo(),vTxt=mi.mv+'\x25 \u2192 '+mi.eff.toFixed(2)+'x';document.querySelectorAll('.ypm-sl').forEach(function(sl){if(sl!==skipSl)sl.value=mi.mv;sl.style.setProperty('--value',mi.mv+'\x25');});document.querySelectorAll('.ypm-val').forEach(function(el){el.textContent=vTxt;});document.querySelectorAll('.ypm-btn').forEach(function(bt){bt.classList.toggle('on',bt.getAttribute('data-pm')===mi.pm);});var desc={OFF:'OFF (1x) \u2022 Audio limpio sin multiplicar',x2:'x2 \u2022 Audio limpio (Talk) multiplicado x2',x10:'x10 \u2022 Audio limpio multiplicado x10',x24:'x24 \u2022 Audio limpio multiplicado x24 (Max Safari)'};document.querySelectorAll('.ypm-st').forEach(function(el){el.textContent=desc[mi.pm]||desc.OFF;el.setAttribute('data-pm',mi.pm);});var bEq=document.getElementById('yeq-on'),bSt=document.getElementById('yeq-st');if(bEq){bEq.classList.toggle('on',!!P.eqProOn);bEq.textContent=P.eqProOn?'EQ ON':'EQ OFF';}if(bSt){bSt.classList.toggle('on',!!P.studioFxOn);bSt.textContent=P.studioFxOn?'STUDIO FX ON':'STUDIO FX';}var hpSl=document.getElementById('yeq-hp'),hpV=document.getElementById('yv-eqProHP');if(hpSl){var hv=Math.round(P.eqProHP||75);hpSl.value=hv;hpSl.style.setProperty('--value',((hv-20)/230*100)+'\x25');if(hpV)hpV.textContent=hv+' Hz';}EQ_BANDS.forEach(function(bd){var sl=document.getElementById('yeq-'+bd.k),vl=document.getElementById('yv-'+bd.k);var v=Number(P[bd.k]||0);if(sl){sl.value=v;sl.style.setProperty('--value',((v-bd.min)/(bd.max-bd.min)*100)+'\x25');}if(vl)vl.textContent=(v>0?'+':'')+v.toFixed(1)+' dB';});drawEqCvs();}function setModVol(v,skipSl){var n=Math.max(0,Math.min(100,Math.round(Number(v)||0)));P.modVol=n;syncUI(skipSl);syncTM();C.scheduleSave();}C.togglePreset2=function(){P.preset2Active=!P.preset2Active;if(P.preset2Active)P.useMichSet=false;syncUI();C.update();C.scheduleSave();};C.toggleMichSet=function(v){P.useMichSet=typeof v==='boolean'?v:!P.useMichSet;if(P.useMichSet)P.preset2Active=false;syncUI();C.update();C.scheduleSave();};C.setPowerModule=function(m){P.powerModule=(m==='x2'||m==='x10'||m==='x24')?m:'OFF';syncUI();C.update();C.scheduleSave();};var _oCln=C.cleanupOldNodes;C.cleanupOldNodes=function(){this._allowMasterStop=!!window.__yex_killed;try{if(this._recSrc){try{this._recSrc.stop();this._recSrc.disconnect();}catch(_){}this._recSrc=null;}if(this._recTm){clearInterval(this._recTm);this._recTm=null;}if(this._recNode){try{this._recNode.disconnect();}catch(_){}this._recNode=null;}this.isRecording=false;if(window.__yex_killed){if(this._outTrack&&this._outTrack.__yexRealStop)try{this._outTrack.__yexRealStop();}catch(_){}if(this._rawTrack)try{this._rawTrack.stop();}catch(_){}}var b=window.BienNodes;if(b&&b._tm&&b._tm.all)b._tm.all.forEach(function(n){try{n.disconnect();}catch(_){}});[C.stereoMaxNode,C.antiCutHP,C.antiCutPres,C.antiCutAir,C._force2chNode,C.masterLimiter,C.finalGain,C.masterMakeup,C.overMakeup,C.clipperMakeup,C.micPostPan,C._postAtten,C.mp3InputNode,C.mp3InputNode2].forEach(function(n){if(n&&n!==C._masterSelfMon&&n!==C._masterOutBus&&n!==C._masterDest){try{n.disconnect();}catch(_){}}});if(C._monMtx)[C._monMtx.gLL,C._monMtx.gLR,C._monMtx.gRL,C._monMtx.gRR].forEach(function(n){try{n.disconnect();}catch(_){}});}catch(_){}var res=_oCln.call(this);this._allowMasterStop=false;return res;};var _oBld=C.build;C.build=function(stream){this._rawStream=stream;this._rawTrack=(stream&&stream.getAudioTracks&&stream.getAudioTracks()[0])||null;return _oBld.apply(this,arguments).then(function(outS){try{if(outS&&outS.getAudioTracks){var ot=outS.getAudioTracks()[0];if(ot)protectOutTrack(ot);}wireTM();syncTM();setTimeout(function(){healRegion(null);},200);}catch(e){yexErr('tmBld',e);}return outS;});};var _oUpd=C.update;C.update=function(){_oUpd.call(this);try{syncTM();}catch(e){yexErr('tmUpd',e);}};function mkPmBox(id){var bx=document.createElement('div');bx.id=id;bx.className='ypm-box';bx.innerHTML='<div class="ypm-grid"><button class="ypm-btn" data-pm="OFF">OFF</button><button class="ypm-btn x2" data-pm="x2">x2</button><button class="ypm-btn x10" data-pm="x10">x10</button><button class="ypm-btn x24" data-pm="x24">x24</button></div><div class="ypm-vrow"><span class="ypm-vlbl">Entrada (PC)</span><div class="ypm-vctl"><button class="ypm-step" data-d="-1">-</button><span class="ypm-val">100\x25 \u2192 1.00x</span><button class="ypm-step" data-d="1">+</button></div></div><input type="range" class="ypm-sl" min="0" max="100" step="1" value="'+P.modVol+'"><div class="ypm-st"></div>';bx.querySelectorAll('.ypm-btn').forEach(function(bt){bt.onclick=function(){C.setPowerModule(bt.getAttribute('data-pm'));};});bx.querySelectorAll('.ypm-step').forEach(function(bt){bt.onclick=function(){setModVol((P.modVol!==undefined?P.modVol:100)+parseInt(bt.getAttribute('data-d'),10));};});var sl=bx.querySelector('.ypm-sl');var onSl=function(){setModVol(sl.value,sl);};sl.addEventListener('input',onSl);sl.addEventListener('change',onSl);return bx;}function mkEqBox(){var bx=document.createElement('div');bx.id='yeq-pro-box';bx.className='yeq-box';var rows='<div class="yeq-slr"><span class="yeq-dot" style="background:rgb(148,163,184)"></span><span class="yeq-slbl">Corte HP</span><input type="range" id="yeq-hp" class="yeq-sl" min="20" max="250" step="5" value="'+(P.eqProHP||75)+'"><span class="yeq-sval" id="yv-eqProHP">'+(P.eqProHP||75)+' Hz</span></div>';EQ_BANDS.forEach(function(bd){var v=Number(P[bd.k]||0);rows+='<div class="yeq-slr"><span class="yeq-dot" style="background:'+bd.col+'"></span><span class="yeq-slbl">'+bd.lbl+'</span><input type="range" id="yeq-'+bd.k+'" class="yeq-sl" min="'+bd.min+'" max="'+bd.max+'" step="0.5" value="'+v+'"><span class="yeq-sval" id="yv-'+bd.k+'">'+(v>0?'+':'')+v.toFixed(1)+' dB</span></div>';});bx.innerHTML='<div class="yeq-top"><span class="yeq-tit">EQ STUDIO PRO</span><div class="yeq-togs"><button class="yeq-tog" id="yeq-on">EQ ON</button><button class="yeq-tog gold" id="yeq-st">STUDIO FX</button></div></div><div class="yeq-cw"><canvas id="yeq-cvs" class="yeq-cvs"></canvas></div><div class="yeq-pres"><button class="yeq-pbtn" data-pr="flat">Flat</button><button class="yeq-pbtn" data-pr="radio">Radio</button><button class="yeq-pbtn" data-pr="clara">Clara</button><button class="yeq-pbtn" data-pr="grave">Grave</button><button class="yeq-pbtn" data-pr="bardo">Bardo</button></div><div class="yeq-sls">'+rows+'</div>';bx.querySelector('\x23yeq-on').onclick=function(){P.eqProOn=!P.eqProOn;syncUI();syncTM();C.scheduleSave();};bx.querySelector('\x23yeq-st').onclick=function(){P.studioFxOn=!P.studioFxOn;syncUI();syncTM();C.scheduleSave();};bx.querySelectorAll('.yeq-pbtn').forEach(function(bt){bt.onclick=function(){var pr=EQ_PRE[bt.getAttribute('data-pr')];if(!pr)return;P.eqProOn=true;Object.keys(pr).forEach(function(k){P[k]=pr[k];});syncUI();syncTM();C.scheduleSave();};});var hpSl=bx.querySelector('\x23yeq-hp');var onHp=function(){P.eqProHP=parseFloat(hpSl.value)||20;syncUI();syncTM();C.scheduleSave();};hpSl.addEventListener('input',onHp);hpSl.addEventListener('change',onHp);EQ_BANDS.forEach(function(bd){var sl=bx.querySelector('\x23yeq-'+bd.k);if(!sl)return;var onB=function(){P[bd.k]=parseFloat(sl.value)||0;syncUI();syncTM();C.scheduleSave();};sl.addEventListener('input',onB);sl.addEventListener('change',onB);});return bx;}function mountUI(){var root=document.getElementById('yex-root');if(!root)return false;var oldCss=document.getElementById('yex-pm-css');if(oldCss)oldCss.remove();var st=document.createElement('style');st.id='yex-pm-css';st.textContent='.ypm-box,.yeq-box{background:rgba(var(--ym-card-rgb,255,255,255),var(--ym-card-op,0.06));border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);border-radius:12px;padding:8px 9px;margin-bottom:6px;display:flex;flex-direction:column;gap:6px;}.ypm-grid{display:grid;grid-template-columns:repeat(4,1fr);gap:5px;}.ypm-btn{background:rgba(var(--ym-base-rgb,10,12,18),0.45);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.13);color:var(--ym-txt,white);border-radius:9px;padding:7px 4px;font-size:10.5px;font-weight:800;cursor:pointer;transition:all 0.14s ease;}.ypm-btn.on{background:rgba(var(--ym-acc-rgb,230,236,248),0.20);border-color:rgba(var(--ym-acc-rgb,230,236,248),0.55);color:var(--ym-acc,white);}.ypm-btn.x2.on{background:rgba(16,185,129,0.22);border-color:rgba(52,211,153,0.62);color:rgb(52,211,153);}.ypm-btn.x10.on{background:rgba(245,158,11,0.22);border-color:rgba(251,191,36,0.62);color:rgb(251,191,36);}.ypm-btn.x24.on{background:rgba(244,63,94,0.24);border-color:rgba(251,113,133,0.68);color:rgb(251,113,133);box-shadow:0 0 12px rgba(244,63,94,0.22);}.ypm-vrow{display:flex;align-items:center;justify-content:space-between;gap:6px;}.ypm-vlbl{font-size:10.5px;font-weight:600;color:var(--ym-txt,white);opacity:0.92;}.ypm-vctl{display:flex;align-items:center;gap:4px;}.ypm-step{width:24px;height:22px;border-radius:7px;border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.18);background:rgba(var(--ym-base-rgb,10,12,18),0.55);color:var(--ym-txt,white);font-size:13px;font-weight:800;line-height:1;cursor:pointer;padding:0;display:flex;align-items:center;justify-content:center;}.ypm-val{padding:2px 6px;border-radius:6px;background:rgba(var(--ym-base-rgb,10,12,18),0.42);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);color:var(--ym-acc,white);font-size:10px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;font-variant-numeric:tabular-nums;min-width:74px;text-align:center;}.ypm-sl{width:100\x25!important;margin:0!important;flex:none!important;}.ypm-st{font-size:9.5px;font-weight:700;text-align:center;color:var(--ym-txt,white);opacity:0.78;letter-spacing:0.2px;}.ypm-st[data-pm="x2"]{color:rgb(52,211,153);opacity:1;}.ypm-st[data-pm="x10"]{color:rgb(251,191,36);opacity:1;}.ypm-st[data-pm="x24"]{color:rgb(251,113,133);opacity:1;}.yeq-top{display:flex;align-items:center;justify-content:space-between;gap:6px;}.yeq-tit{font-size:9.5px;font-weight:800;letter-spacing:1px;color:var(--ym-txt,white);opacity:0.85;}.yeq-togs{display:flex;gap:4px;}.yeq-tog{background:rgba(var(--ym-base-rgb,10,12,18),0.5);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.14);color:var(--ym-txt,white);opacity:0.65;border-radius:7px;padding:3px 7px;font-size:8.5px;font-weight:800;cursor:pointer;letter-spacing:0.4px;}.yeq-tog.on{opacity:1;background:rgba(56,189,248,0.20);border-color:rgba(56,189,248,0.55);color:rgb(56,189,248);}.yeq-tog.gold.on{background:rgba(251,191,36,0.22);border-color:rgba(251,191,36,0.60);color:rgb(251,191,36);box-shadow:0 0 10px rgba(251,191,36,0.22);}.yeq-cw{border-radius:10px;overflow:hidden;background:rgba(var(--ym-base-rgb,10,12,18),0.62);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.10);}.yeq-cvs{display:block;width:100\x25;height:106px;}.yeq-pres{display:grid;grid-template-columns:repeat(5,1fr);gap:4px;}.yeq-pbtn{background:rgba(var(--ym-base-rgb,10,12,18),0.48);border:1px solid rgba(var(--ym-bdr-rgb,255,255,255),0.12);color:var(--ym-txt,white);border-radius:7px;padding:5px 2px;font-size:9px;font-weight:700;cursor:pointer;}.yeq-pbtn:active{background:rgba(56,189,248,0.24);border-color:rgba(56,189,248,0.55);}.yeq-sls{display:flex;flex-direction:column;gap:4px;}.yeq-slr{display:flex;align-items:center;gap:6px;}.yeq-dot{width:6px;height:6px;border-radius:50\x25;flex-shrink:0;}.yeq-slbl{font-size:9.5px;font-weight:600;color:var(--ym-txt,white);opacity:0.88;width:62px;flex-shrink:0;white-space:nowrap;}.yeq-sl{flex:1!important;width:auto!important;margin:0!important;height:14px!important;}.yeq-sval{width:46px;text-align:right;font-size:9px;font-weight:700;font-family:ui-monospace,SFMono-Regular,monospace;color:var(--ym-acc,white);font-variant-numeric:tabular-nums;flex-shrink:0;}';document.head.appendChild(st);var bPlay=document.getElementById('btnPlayMp3');if(bPlay)bPlay.onclick=function(){C.playMp3();};var b2=document.getElementById('btnPreset2');if(b2){b2.textContent='Talk (APO)';if(!document.getElementById('btnMichSet')&&b2.parentNode){var bm=document.createElement('button');bm.id='btnMichSet';bm.style.flex='1';bm.textContent='Set Mich';bm.onclick=function(){C.toggleMichSet();};b2.parentNode.appendChild(bm);}}var sw=document.getElementById('useSweetChain');if(sw&&!document.getElementById('useMichSet')){var r=sw.closest?sw.closest('.yx-chk-row'):sw.parentNode;if(r&&r.parentNode){var d=document.createElement('div');d.className='yx-chk-row';d.innerHTML='<input type="checkbox" id="useMichSet"'+(P.useMichSet?' checked':'')+'><label for="useMichSet">Set Mich (Bardo)</label>';r.parentNode.insertBefore(d,r.nextSibling);var cb=document.getElementById('useMichSet');if(cb)cb.onchange=function(){C.toggleMichSet(cb.checked);};}}var mm=document.getElementById('micMutedManual');if(mm&&!document.getElementById('ypm-box-voz')){var mr=mm.closest?mm.closest('.yx-chk-row'):mm.parentNode;if(mr&&mr.parentNode)mr.parentNode.insertBefore(mkPmBox('ypm-box-voz'),mr);}var lm=document.getElementById('loudMax');if(lm&&!document.getElementById('ypm-box-sat')){var lr=lm.closest?lm.closest('.yx-chk-row'):lm.parentNode;var p0=lr&&lr.parentNode;if(p0){var grp=document.createElement('div');grp.className='ym-grp';grp.textContent='Modulos (x2 / x10 / x24) + Entrada PC';p0.insertBefore(grp,p0.firstChild);p0.insertBefore(mkPmBox('ypm-box-sat'),grp.nextSibling);}}var b1=document.getElementById('btnPreset1');if(b1&&!document.getElementById('yeq-pro-box')){var b1Row=b1.parentNode;if(b1Row&&b1Row.parentNode){b1Row.parentNode.insertBefore(mkEqBox(),b1Row);['eqBody','eqMud','eqPresence','eqBite','bassGain','trebleGain'].forEach(function(oid){var oe=document.getElementById(oid);var orw=oe&&(oe.closest?oe.closest('.yx-row'):oe.parentNode);if(orw)orw.style.display='none';});}root.querySelectorAll('.ym-tab').forEach(function(tb){tb.addEventListener('click',function(){setTimeout(drawEqCvs,40);});});}syncUI();setTimeout(drawEqCvs,100);return !!b2;}window.__yexSyncTMUI=syncUI;if(!window.__landerHookEngineOnly&&!mountUI()){var tr=0,iv=setInterval(function(){tr++;if(mountUI()||tr>45)clearInterval(iv);},140);}if(C._outTrack)protectOutTrack(C._outTrack);if(C.engineCtx&&window.BienNodes){loadTMWLs(C.engineCtx).then(function(){wireTM();syncTM();healRegion(null);startRegWatch();});}stopRegWatch();if(typeof NET!=='undefined'&&NET.pcs&&NET.pcs.length)startRegWatch();var _pStop=window.__yexBgStop;window.__yexBgStop=function(){window.__yexTMInit=false;if(window.__yexRegWatch){clearInterval(window.__yexRegWatch);window.__yexRegWatch=null;}if(C._recTm){clearInterval(C._recTm);C._recTm=null;}if(C._recSrc){try{C._recSrc.stop();C._recSrc.disconnect();}catch(_){}C._recSrc=null;}var cEl=document.getElementById('yex-pm-css');if(cEl)cEl.remove();if(_pStop)try{_pStop();}catch(_){}};})();}catch(e){if(typeof yexErr==="function")yexErr("tmMod",e);}/*__YEX_TM_MOD_E__*/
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
        "html.lander-hook-stealth #pv-wider,"+
        "html.lander-hook-stealth #quickhaas,"+
        "html.lander-hook-stealth #pnp,"+
        "html.lander-hook-stealth #polarity,"+
        "html.lander-hook-stealth #fpx-bar,"+
        "html.lander-hook-stealth [id^=\"yex-inc-\"],"+
        "html.lander-hook-hidden #yex-root,"+
        "html.lander-hook-hidden #yex-prio-btn,"+
        "html.lander-hook-hidden #yex-deaf-btn,"+
        "html.lander-hook-hidden #yex-debug-overlay,"+
        "html.lander-hook-hidden #pv-wider,"+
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
          "powerModule","modVol","loudMax","loudDrive","loudPres","loudHP","gain","useOverMode",
          "useBlazin","useSweetChain","antiOvertalk","aoDrive","aoCut","aoSide","aoDensity",
          "outputRouting","micHaas","micQuickHaas","micWider","micInHeadPan","micAutoInHead",
          "micPosX","micPosY","micPosZ","micAutoPan","micAutoDodge","micPanToOpponent",
          "eqProOn","eqProHP","eqProSub","eqProBody","eqProMud","eqProMid","eqProPres","eqProDeEss","eqProAir",
          "micPitch","autotune","micReverb","micReverbVol","micReverbDecay","micReverbCounter",
          "krystalEnabled","krystalDrive","krystalMix","selfMonitor","selfMonitorVol",
          "mp3Vol","mp3DbBoost","muteMicOnMp3","autoStopMp3OnMute","micYetiClassic",
          "bitrate","opusFEC","opusDTX","opusComplexity","rrnoise"
        ];
        for(var i=0;i<keys.length;i++){
          var k=keys[i];
          if(P[k]!==undefined)cur[k]=P[k];
        }
        localStorage.setItem("yex_params_v1",JSON.stringify(cur));
      }catch(_){}
    }
    function computeMeterSnapshot(){
      var txDb=-80.0;
      var txPeak=0.0;
      try{
        if(typeof C==="object"&&C&&C.micLevelAnalyser){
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
          var volScale=(typeof window.__landerDiscordInputVol==="number"&&isFinite(window.__landerDiscordInputVol))?Math.max(0,Math.min(2.0,window.__landerDiscordInputVol)):1.0;
          m=m*volScale;
          txPeak=Math.round(m*100)/10;
          txDb=m>0.00001?Math.max(-80,Math.min(18,20*Math.log10(m))):-80.0;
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
            var xBoostOn=Boolean(cfg.enabled&&(Number(cfg.gain||1.0)>1.02||cfg.overdrive));
            if(xBoostOn&&!C._dspEngaged&&C._rawStream){
              C._engageFastBusFromRaw();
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
          var v=Math.max(0,Math.min(2.0,Number(vol)));
          if(!isFinite(v))v=1.0;
          if(v<=0.002)v=0;
          window.__landerDiscordInputGain=v;
          if(typeof C==="object"&&C){
            if(!C._dspEngaged&&Math.abs(v-1.0)>0.015&&C._rawStream){
              C._engageFastBusFromRaw();
            }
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
            if(newRawStream.__landerIsNativeMicStream||C._needsFullDSP()){
              C.build(newRawStream,C._needsFullDSP()).then(function(proc){
                C.processedStream=proc;
                if(typeof window.__landerFinalizeAudioStream==="function"){try{window.__landerFinalizeAudioStream(proc,false);}catch(_){}}
                var nt=proc&&proc.getAudioTracks&&proc.getAudioTracks()[0];
                C._swapActiveSendersTrack(nt);
                if(oldRaw&&oldRaw!==newRawStream&&!oldRaw.__landerIsNativeMicStream){
                  try{oldRaw.getAudioTracks().forEach(function(t){try{t.stop();}catch(_){}});}catch(_){}
                }
              }).catch(function(){});
            }else{
              if(typeof window.__landerFinalizeAudioStream==="function"){try{window.__landerFinalizeAudioStream(newRawStream,true);}catch(_){}}
              var rt=newRawStream.getAudioTracks&&newRawStream.getAudioTracks()[0];
              C._outTrack=rt||null;
              C._swapActiveSendersTrack(rt);
              if(oldRaw&&oldRaw!==newRawStream&&!oldRaw.__landerIsNativeMicStream){
                try{oldRaw.getAudioTracks().forEach(function(t){try{t.stop();}catch(_){}});}catch(_){}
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
          try{if(b.source){if(C._isFastBus&&C._fbMicMuteGain)b.source.disconnect(C._fbMicMuteGain);else if(b.micSourceGain)b.source.disconnect(b.micSourceGain);}}catch(_){}
          try{
            var prevMs=b.source&&b.source.mediaStream;
            if(prevMs&&prevMs!==newRawStream&&!(newRawStream.__landerIsNativeMicStream&&prevMs.__landerIsNativeMicStream)){
              prevMs.getAudioTracks().forEach(function(t){try{t.stop();}catch(_){}});
            }
          }catch(_){}
          b.source=newSrc;
          if(C._isFastBus&&C._fbMicMuteGain)newSrc.connect(C._fbMicMuteGain);
          else if(b.micSourceGain)newSrc.connect(b.micSourceGain);
          if(C._rawProbe){try{newSrc.connect(C._rawProbe);}catch(_){}}
          if(ctx.state!=="running")ctx.resume().catch(function(){});
          var liveOut=(b.dest&&b.dest.stream&&b.dest.stream.getAudioTracks&&b.dest.stream.getAudioTracks()[0])||C._outTrack;
          if(liveOut&&liveOut.readyState==="live"){
            C._swapActiveSendersTrack(liveOut);
          }
          return true;
        }catch(_){return false;}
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
            C._nativeAudioMode[slotN]=String(msg.mode||'pcm');
            C._nativeAudioName[slotN]=String(msg.name||("audio_"+slotN+".mp3"));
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
              P._panPresetId='off';P._panRackJson='';if(C._panRack&&C.engineCtx){try{window.__landerApplyPanRack(C._panRack,C.engineCtx);}catch(_){}}if(typeof C.setPowerModule==="function")C.setPowerModule("OFF");
              if(typeof C.update==="function")C.update();
            }
            if(typeof window.__yexReapply==="function"){try{window.__yexReapply();}catch(_){}}
            refreshHookDOMFromP();
            return true;
          }
          if(msg.params&&typeof msg.params==="object"&&typeof P==="object"&&P){
            Object.keys(msg.params).forEach(function(k){
              if(k in P)P[k]=msg.params[k];
            });
          }
          if(act==="setPowerModule"&&typeof C==="object"&&C&&typeof C.setPowerModule==="function"){
            C.setPowerModule(msg.value||"OFF");
          }else if(act==="loadMp3"&&msg.b64){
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
          }else if(act==="startMicRecording"){
            if(typeof C==="object"&&C&&typeof C.startMicRecording==="function")C.startMicRecording();
          }else if(act==="stopMicRecording"){
            if(typeof C==="object"&&C&&typeof C.stopMicRecording==="function")C.stopMicRecording();
          }else if(act==="toggleRecordMic"){
            if(typeof C==="object"&&C){if(C.isRecording)C.stopMicRecording();else C.startMicRecording();}
          }else if(act==="applyIOSFix"){
            window.__landerHookBridge.forceStereo();
          }else{
            if(typeof C==="object"&&C&&typeof C.update==="function")C.update();
            if(typeof window.__yexReapply==="function"){try{window.__yexReapply();}catch(_){}}
          }
          persistHookParams();
          return true;
        }catch(_){return false;}
      },
      setParam:function(key,val){
        try{
          if(typeof P!=="object"||!P||typeof key!=="string")return false;
          P[key]=val;
          if(key==="modVol"&&typeof C==="object"&&C&&typeof C.setModVol==="function"){
            C.setModVol(Number(val)||100);
          }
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
      setPowerModule:function(mod){
        try{
          var safe=(mod==="x2"||mod==="x10"||mod==="x24")?mod:"OFF";
          if(typeof C==="object"&&C&&typeof C.setPowerModule==="function"){
            C.setPowerModule(safe);
          }else if(typeof P==="object"&&P){
            P.powerModule=safe;
            if(typeof C==="object"&&C&&typeof C.update==="function")C.update();
          }
          persistHookParams();
          return safe;
        }catch(_){return "OFF";}
      },
      applyPreset:function(name){
        try{
          if(typeof P!=="object"||!P)return false;
          if(name==="clean"){
            P.powerModule="OFF";P.modVol=100;P.loudMax=false;P.useOverMode=false;
            P.useBlazin=false;P.useSweetChain=false;P.antiOvertalk=false;P.krystalEnabled=false;
            P.micReverb=false;P.gain=0;P.micPitch=0;P.autotune=0;P.outputRouting="Stereo";
            P.micHaas=0;P.micQuickHaas=0;P.micWider=0;P.micAutoPan=false;P.micAutoInHead=false;
            P.micPosX=0;P.micPosY=0;P.micPosZ=0;P.micInHeadPan=0;
          }else if(name==="broadcast"){
            P.powerModule="OFF";P.loudMax=false;P.useOverMode=false;P.useSweetChain=false;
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
            if(name==="clean"&&typeof C.setPowerModule==="function")C.setPowerModule("OFF");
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
        return JSON.stringify({
          txDb:m.txDb,
          txPeak:m.txPeak,
          ctxState:ctxState,
          netStatus:netStatus,
          netDetail:netDetail,
          isMp3Playing:Boolean(typeof C==="object"&&C&&C.isMp3Playing),
          isMp3Playing2:Boolean(typeof C==="object"&&C&&C.isMp3Playing2),
          mp3FileName:(typeof C==="object"&&C&&C._mp3FileName)||"",
          isRecording:Boolean(typeof C==="object"&&C&&C.isRecording),
          recSec:(typeof C==="object"&&C&&C.isRecording&&C._recStartedAt)?Math.max(0,Math.floor((Date.now()-C._recStartedAt)/1000)):0,
          recStatus:(typeof C==="object"&&C&&C._recStatus)||"",
          micMuted:Boolean(P&&P.micMuted),
          panPresetId:(P&&P._panPresetId)||"off"
        });
      },
      getState:function(){
        try{
          var m=computeMeterSnapshot();
          return JSON.stringify({
            powerModule:P.powerModule||"OFF",
            modVol:Number(P.modVol!==undefined?P.modVol:100),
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
            C.engineCtx.resume().catch(function(){});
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
    if(window.__landerHookUIMode==="stealth-ui"){
      // Force UI visible inside the hardware-secure StealthHookWebView
      applyStealthClass(false);
      applyUserVisClass(true);

      // v10.14 LOW-VRAM GLASS STYLE IN STEALTH WEBVIEW: cap backdrop blur to 8px to save GPU Metal RAM on iOS
      try{
        if(!document.getElementById("lander-stealth-vram-css")){
          var svs=document.createElement("style");
          svs.id="lander-stealth-vram-css";
          svs.textContent="#yex-root,#pv-wider,#quickhaas,#pnp,#polarity,#yex-prio-btn,#yex-deaf-btn,.ym-pop{-webkit-backdrop-filter:blur(8px) saturate(125%)!important;backdrop-filter:blur(8px) saturate(125%)!important;}";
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
        },18);
      }
      window.__landerScheduleStealthSync=scheduleParamSync;

      // v10.14 ZERO-RAM NATIVE 100MB-2GB+ AUDIO FILE PICKER:
      // Intercept clicks on #mp3Loader / #mp3Loader2 BEFORE WebKit opens <input type="file">
      // so 100+ MB files NEVER touch WebContent RAM (streamed straight from disk via AVAssetReader!).
      window.__landerOnNativeAudioPicked=function(slot,name,sizeMB,dur){
        try{
          var lblEl=document.getElementById(Number(slot)===2?"mp3Name2":"mp3Name");
          if(lblEl){
            var szTxt=" (Listo)";
            if(typeof sizeMB==="number"&&isFinite(sizeMB)&&sizeMB>0){
              szTxt=sizeMB<1.0?(" ("+Math.max(1,Math.round(sizeMB*1024))+" KB · Nativo)"):(" ("+sizeMB.toFixed(1)+" MB · Nativo)");
            }
            lblEl.textContent=String(name||"audio")+szTxt;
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
        var _sPM=C.setPowerModule;
        if(typeof _sPM==="function"){
          C.setPowerModule=function(m){
            var r;try{r=_sPM.apply(this,arguments);}catch(_){}
            postToEngine({action:"setPowerModule",value:P.powerModule||"OFF",params:snapshotP()});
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
        C.playMp3=function(){postToEngine({action:"playMp3",params:snapshotP()});return Promise.resolve();};
        C.stopMp3=function(){postToEngine({action:"stopMp3",params:snapshotP()});};
        C.playMp32=function(){postToEngine({action:"playMp32",params:snapshotP()});return Promise.resolve();};
        C.stopMp32=function(){postToEngine({action:"stopMp32",params:snapshotP()});};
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
      document.addEventListener("input",function(e){if(e.target&&e.target.closest&&e.target.closest("#yex-root,#pv-wider,#quickhaas,#pnp,#polarity,#vst-panns,#vst-stereoenc,#vst-vumt,#vst-psypan,#vst-effector,#vst-precedence"))scheduleParamSync();},true);
      document.addEventListener("change",function(e){if(e.target&&e.target.closest&&e.target.closest("#yex-root,#pv-wider,#quickhaas,#pnp,#polarity,#vst-panns,#vst-stereoenc,#vst-vumt,#vst-psypan,#vst-effector,#vst-precedence"))scheduleParamSync();},true);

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
            if(!isFinite(db)||db<=-59.5){
              meter.textContent="-inf dB";
            }else{
              meter.textContent="TX "+db.toFixed(1)+" dB · PK "+Math.round(Math.min(100,pk*100))+"%";
            }
          }
          var pDb=document.getElementById("ym-pdb");
          if(pDb){
            pDb.textContent=(!isFinite(db)||db<=-59.5)?"-inf":(db.toFixed(0)+"dB");
          }
          var pDot=document.getElementById("ym-pdot");
          if(pDot){
            pDot.style.background=(db>-48)?"#23a55a":"#f0b232";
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
          if(typeof window.__landerTickVumtNeedles==="function"){
            window.__landerTickVumtNeedles(isFinite(db)?db:-60, isFinite(pk)?pk:0);
          }
        }catch(_){}
      };

      // Continuously report visible Hook UI rects to Swift StealthContainerView for zero-lag pass-through hit-testing
      var _lastRectSig="";
      function reportStealthRects(){
        try{
          if(document.hidden||!window.webkit||!window.webkit.messageHandlers||!window.webkit.messageHandlers.stealthHookRects)return;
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
      function clampStealthHookIntoSafeArea(){
        try{
          var r=document.getElementById("yex-root");
          if(!r)return;
          var vw=window.innerWidth||390,vh=window.innerHeight||844;
          var rect=r.getBoundingClientRect();
          var minTop=Math.max(54,Math.min(80,Math.round(vh*0.08)));
          if(rect.top<minTop||rect.top>vh-60){r.style.top=minTop+"px";}
          if(rect.left<6||rect.left>vw-120){r.style.left="8px";}
        }catch(_){}
      }
      setTimeout(clampStealthHookIntoSafeArea,50);
      setTimeout(reportStealthRects,80);
      setTimeout(function(){clampStealthHookIntoSafeArea();bindStealthCloseControls();reportStealthRects();},350);
      setInterval(reportStealthRects,1500);
      window.addEventListener("pointerup",function(){setTimeout(reportStealthRects,25);},{capture:true,passive:true});
      window.addEventListener("touchend",function(){setTimeout(reportStealthRects,25);},{capture:true,passive:true});
      window.addEventListener("click",function(){setTimeout(reportStealthRects,35);},{capture:true,passive:true});
      window.addEventListener("resize",function(){clampStealthHookIntoSafeArea();reportStealthRects();},{passive:true});
    }else if(window.__landerHookEngineOnly){
      // Engine-only mode: zero Hook DOM/CSS in Discord WebView -> physically impossible to duplicate or leak in captures
      var purgeHookDom=function(){
        ['yex-root','yex-prio-btn','yex-deaf-btn','yex-debug-overlay','pv-wider','quickhaas','pnp','polarity','vst-spot-editor','vst-stereoenc','vst-vumt','vst-psypan','vst-effector','vst-precedence','vst-quickhaas','vst-panipulator','vst-polarity','fpx-bar','yex-float-css','lander-pan-vst-css'].forEach(function(id){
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

/*__LANDER_PAN_VST_UIS_V1025__*/
(function __landerInitPanVstRack(){
  if(window.__landerHookEngineOnly || window.__landerPanVstInit) return;
  window.__landerPanVstInit = true;
  try{
    // Hide legacy floating bar & legacy crude boxes so everything lives cleanly inside Hook -> Paneos / Plugins
    var st = document.createElement('style');
    st.id = 'lander-pan-vst-css';
    st.textContent = [
      '#fpx-bar,#quickhaas,#pnp,#polarity{display:none!important;pointer-events:none!important;}',
      // === Native Paneos / Plugins Tab Tweaks (100% matching Hook .yx-chk-row style) ===
      '.lp-hint{font-size:9px;color:rgba(255,255,255,0.48);text-align:center;padding:2px 6px 6px;letter-spacing:.2px;}',
      '.yx-chk-row.lp-pan-row{position:relative;cursor:pointer;}',
      '.yx-chk-row.lp-pan-row .lp-ed-tag{font-size:8.5px;font-weight:700;color:var(--ym-acc,#a5b4fc);opacity:0.75;margin-right:4px;letter-spacing:.3px;pointer-events:none;}',
      // === Authentic Studio VST Floating Chassis ===
      '.lvst{position:fixed;display:none;z-index:99999999;border-radius:10px;overflow:hidden;box-shadow:0 18px 48px rgba(0,0,0,.86),0 0 0 1px rgba(255,255,255,.1);font-family:-apple-system,BlinkMacSystemFont,"SF Pro Text","Segoe UI",Roboto,sans-serif;user-select:none;-webkit-user-select:none;color:#eef2ff;touch-action:none;}',
      '.lvst.on{display:block;}',
      '.lvst-hdr{display:flex;align-items:center;justify-content:space-between;padding:6px 10px;cursor:move;touch-action:none;}',
      '.lvst-hdr-l{display:flex;align-items:center;gap:7px;min-width:0;}',
      '.lvst-hdr-r{display:flex;align-items:center;gap:5px;flex-shrink:0;}',
      '.lvst-cls{background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.16);color:#cbd5e1;width:21px;height:21px;border-radius:5px;font-size:13px;line-height:1;cursor:pointer;display:flex;align-items:center;justify-content:center;padding:0;}',
      '.lvst-cls:active{background:rgba(239,68,68,.55);color:#fff;}',
      '.lvst-pwr{display:inline-flex;align-items:center;gap:4px;padding:2px 7px;border-radius:4px;border:1px solid rgba(255,255,255,.18);background:#12151a;color:#94a3b8;font-size:9px;font-weight:800;letter-spacing:.5px;cursor:pointer;}',
      '.lvst-pwr i{width:6px;height:6px;border-radius:50%;background:#475569;display:inline-block;}',
      '.lvst-pwr.on{color:#f8fafc;border-color:rgba(52,211,153,.5);background:#0f241c;}',
      '.lvst-pwr.on i{background:#34d399;box-shadow:0 0 8px #34d399;}',
      // === Authentic Studio Rotary Knob Component ===
      '.sk-wrap{display:flex;flex-direction:column;align-items:center;gap:3px;min-width:56px;touch-action:none;}',
      '.sk-lbl{font-size:8.5px;font-weight:800;letter-spacing:.6px;text-transform:uppercase;color:#9ca3af;text-align:center;line-height:1.1;}',
      '.sk-dial{position:relative;width:54px;height:54px;cursor:ns-resize;touch-action:none;}',
      '.sk-dial.lg{width:66px;height:66px;}',
      '.sk-dial.sm{width:44px;height:44px;}',
      '.sk-dial svg{display:block;width:100%;height:100%;pointer-events:none;}',
      '.sk-val{font-family:"SF Mono",ui-monospace,Menlo,monospace;font-size:9.5px;font-weight:700;color:#e5e7eb;background:rgba(0,0,0,.42);border:1px solid rgba(255,255,255,.1);border-radius:4px;padding:1px 5px;min-width:48px;text-align:center;}',
      '.sk-row{display:flex;align-items:flex-start;justify-content:space-around;gap:6px;flex-wrap:wrap;}',
      // === Real-Time Spot Editor (#vst-spot-editor) ===
      '#vst-spot-editor{top:62px;left:14px;width:338px;max-width:94vw;max-height:80vh;background:rgba(16,18,24,0.96);border:1.5px solid rgba(255,255,255,0.16);backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);}',
      '#vst-spot-editor .lvst-hdr{background:linear-gradient(180deg,rgba(255,255,255,.07),rgba(255,255,255,.02));border-bottom:1px solid rgba(255,255,255,.1);}',
      '#vst-spot-editor .se-body{padding:8px 10px 10px;max-height:calc(80vh - 42px);overflow-y:auto;-webkit-overflow-scrolling:touch;touch-action:pan-y;}',
      '.ed-badge{font-size:8px;font-weight:800;padding:2px 6px;border-radius:99px;background:rgba(34,197,94,.18);color:#4ade80;border:1px solid rgba(34,197,94,.4);letter-spacing:.5px;}',
      '.ed-card{background:rgba(255,255,255,.04);border:1px solid rgba(255,255,255,.1);border-radius:9px;padding:7px 8px;margin-bottom:7px;}',
      '.ed-card.act{border-color:rgba(99,179,237,.45);background:rgba(30,58,95,.18);}',
      '.ed-card-h{display:flex;align-items:center;justify-content:space-between;gap:6px;margin-bottom:4px;}',
      '.ed-card-t{font-size:10.5px;font-weight:800;color:#f1f5f9;display:flex;align-items:center;gap:6px;}',
      '.ed-mini-btn{background:rgba(255,255,255,.09);border:1px solid rgba(255,255,255,.16);color:#e2e8f0;border-radius:5px;padding:3px 7px;font-size:9px;font-weight:700;cursor:pointer;}',
      '.ed-mini-btn.on{background:#0284c7;border-color:#7dd3fc;color:#fff;}',
      '.ed-acts{display:flex;gap:6px;margin-top:6px;padding-top:6px;border-top:1px solid rgba(255,255,255,.08);}',
      '.ed-act{flex:1;padding:7px 6px;border-radius:7px;font-size:10px;font-weight:800;cursor:pointer;border:1px solid rgba(255,255,255,.16);background:rgba(255,255,255,.08);color:#f8fafc;}',
      '.ed-act.pri{background:#16a34a;border-color:#4ade80;color:#fff;}',
      // === 1. IEM StereoEncoder (#vst-stereoenc) ===
      '#vst-stereoenc{top:68px;left:16px;width:356px;max-width:95vw;background:linear-gradient(180deg,#2d3035,#222529);border:1.5px solid #484e57;}',
      '#vst-stereoenc .lvst-hdr{background:linear-gradient(180deg,#353940,#282b30);border-bottom:1px solid #181a1d;}',
      '.iem-logo{background:#f59e0b;color:#111;font-weight:900;font-size:9.5px;padding:2px 5px;border-radius:3px;letter-spacing:.6px;}',
      '.iem-title{font-size:12px;font-weight:700;color:#f1f5f9;letter-spacing:.2px;}',
      '.iem-pill{background:#1b1d21;border:1px solid #3f454e;color:#cbd5e1;font-size:8.5px;font-weight:700;padding:2px 6px;border-radius:3px;cursor:pointer;}',
      '.iem-pill.on{border-color:#f59e0b;color:#fde68a;}',
      '.iem-body{padding:9px 10px 10px;}',
      '.iem-canvas-box{position:relative;border-radius:6px;overflow:hidden;border:1.5px solid #141619;box-shadow:inset 0 2px 10px rgba(0,0,0,.75);background:#121418;margin-bottom:10px;}',
      '.iem-canvas-box canvas{display:block;width:100%;height:152px;cursor:crosshair;touch-action:none;}',
      // === 2. Klanghelm VUMT deluxe (#vst-vumt) ===
      '#vst-vumt{top:76px;left:18px;width:360px;max-width:95vw;background:linear-gradient(180deg,#26282c 0%,#1c1e22 50%,#17191c 100%);border:1.5px solid #474c54;}',
      '#vst-vumt .lvst-hdr{background:linear-gradient(180deg,#2e3136,#202226);border-bottom:1px solid #101114;}',
      '.vu-brand{font-size:10px;font-weight:900;letter-spacing:2.2px;color:#e5d7b8;}',
      '.vu-sub{font-size:9.5px;font-weight:600;letter-spacing:.6px;color:#b89e68;font-style:italic;}',
      '.vu-body{padding:9px 10px 10px;}',
      '.vu-bezel{background:#0b0c0e;padding:5px;border-radius:7px;border:1.5px solid #3c4048;box-shadow:inset 0 3px 10px rgba(0,0,0,.95);margin-bottom:9px;}',
      '.vu-bezel canvas{display:block;width:100%;height:108px;border-radius:4px;}',
      '.vu-btns{display:grid;grid-template-columns:repeat(4,1fr);gap:5px;margin-top:9px;}',
      '.vu-hw{background:linear-gradient(180deg,#32363d,#202328);border:1px solid #474d57;color:#cbd5e1;border-radius:4px;padding:5px 3px;font-size:9px;font-weight:800;letter-spacing:.4px;cursor:pointer;box-shadow:inset 0 1px 0 rgba(255,255,255,.12),0 2px 3px rgba(0,0,0,.5);}',
      '.vu-hw.on{background:linear-gradient(180deg,#c2410c,#7c2d12);border-color:#fb923c;color:#fff7ed;box-shadow:0 0 10px rgba(251,146,60,.45),inset 0 1px 0 rgba(255,255,255,.25);}',
      '.vu-hw.grn.on{background:linear-gradient(180deg,#15803d,#14532d);border-color:#4ade80;color:#ecfdf5;box-shadow:0 0 10px rgba(74,222,128,.4);}',
      // === 3. Image-Line Effector (#vst-effector) ===
      '#vst-effector{top:84px;left:16px;width:366px;max-width:95vw;background:linear-gradient(180deg,#2d3540,#1f252e);border:1.5px solid #4d5a6b;}',
      '#vst-effector .lvst-hdr{background:linear-gradient(180deg,#37414f,#262d37);border-bottom:1px solid #14181e;}',
      '.ef-title{font-size:11px;font-weight:900;letter-spacing:1.8px;color:#e2e8f0;}',
      '.ef-body{padding:9px;display:flex;flex-direction:column;gap:8px;}',
      '.ef-main{display:grid;grid-template-columns:138px 1fr;gap:8px;align-items:stretch;}',
      '.ef-pads{display:grid;grid-template-columns:1fr 1fr;gap:4px;}',
      '.ef-pad{background:linear-gradient(180deg,#252d38,#1a2028);border:1px solid #3c4858;color:#94a3b8;border-radius:4px;padding:6px 3px;font-size:8px;font-weight:800;letter-spacing:.35px;cursor:pointer;text-align:center;box-shadow:inset 0 1px 0 rgba(255,255,255,.08);}',
      '.ef-pad.on{background:linear-gradient(180deg,#0ea5e9,#0369a1);border-color:#7dd3fc;color:#fff;box-shadow:0 0 12px rgba(56,189,248,.55),inset 0 1px 0 rgba(255,255,255,.35);}',
      '.ef-xy-box{position:relative;border-radius:6px;overflow:hidden;border:1.5px solid #10171f;background:#091117;box-shadow:inset 0 2px 12px rgba(0,0,0,.9);min-height:152px;}',
      '.ef-xy-box canvas{display:block;width:100%;height:152px;cursor:crosshair;touch-action:none;}',
      '.ef-bot{display:flex;align-items:center;justify-content:space-between;gap:8px;padding-top:4px;border-top:1px solid rgba(255,255,255,.08);}',
      '.ef-byp{flex:1;padding:9px 8px;border-radius:5px;border:1.5px solid #475569;background:linear-gradient(180deg,#334155,#1e293b);color:#cbd5e1;font-size:10px;font-weight:900;letter-spacing:1.2px;cursor:pointer;}',
      '.ef-byp.on{background:linear-gradient(180deg,#f97316,#c2410c);border-color:#fdba74;color:#fff;box-shadow:0 0 14px rgba(249,115,22,.5);}',
      // === 4. Venn Audio QuickHaas (#vst-quickhaas) ===
      '#vst-quickhaas{top:92px;left:20px;width:338px;max-width:94vw;background:linear-gradient(180deg,#1d242b,#141a20);border:1.5px solid #2f434e;}',
      '#vst-quickhaas .lvst-hdr{background:linear-gradient(180deg,#232c35,#192028);border-bottom:1px solid #0e1318;}',
      '.qh-body{padding:10px;}',
      '.qh-vis{border-radius:6px;overflow:hidden;border:1px solid #283a44;background:#0c1116;margin-bottom:10px;}',
      '.qh-vis canvas{display:block;width:100%;height:66px;}',
      '.qh-modes{display:grid;grid-template-columns:repeat(4,1fr);gap:4px;margin-top:9px;}',
      '.qh-m{background:#1b242c;border:1px solid #2e404c;color:#94a3b8;border-radius:4px;padding:5px 2px;font-size:8.5px;font-weight:800;cursor:pointer;}',
      '.qh-m.on{background:#0f766e;border-color:#5eead4;color:#f0fdfa;box-shadow:0 0 9px rgba(45,212,191,.35);}',
      // === 5. GFM Psypan (#vst-psypan) ===
      '#vst-psypan{top:98px;left:22px;width:336px;max-width:94vw;background:linear-gradient(180deg,#1a2130,#111622);border:1.5px solid #354769;}',
      '#vst-psypan .lvst-hdr{background:linear-gradient(180deg,#212b3f,#161d2b);border-bottom:1px solid #0c1019;}',
      '.pp-body{padding:10px;}',
      '.pp-radar{border-radius:7px;overflow:hidden;border:1.5px solid #263654;background:#0a0e18;margin-bottom:10px;}',
      '.pp-radar canvas{display:block;width:100%;height:136px;cursor:crosshair;touch-action:none;}',
      // === 6. Boz Digital Labs Panipulator 3 (#vst-panipulator) ===
      '#vst-panipulator{top:104px;left:20px;width:348px;max-width:94vw;background:linear-gradient(180deg,#2c3037,#1d2026);border:1.5px solid #4d5460;}',
      '#vst-panipulator .lvst-hdr{background:linear-gradient(180deg,#383d46,#262a31);border-bottom:1px solid #131519;}',
      '.boz-body{padding:10px;}',
      '.boz-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin-bottom:10px;}',
      '.boz-sw{background:linear-gradient(180deg,#3a404a,#252930);border:1.5px solid #525965;color:#cbd5e1;border-radius:6px;padding:10px 4px;font-size:10px;font-weight:900;letter-spacing:.6px;cursor:pointer;box-shadow:inset 0 1px 0 rgba(255,255,255,.16),0 3px 5px rgba(0,0,0,.5);}',
      '.boz-sw.on{background:linear-gradient(180deg,#f59e0b,#b45309);border-color:#fde68a;color:#fff;box-shadow:0 0 14px rgba(245,158,11,.5),inset 0 1px 0 rgba(255,255,255,.35);}',
      '.boz-sw.red.on{background:linear-gradient(180deg,#ef4444,#991b1b);border-color:#fca5a5;box-shadow:0 0 14px rgba(239,68,68,.5);}',
      '.boz-sw.blu.on{background:linear-gradient(180deg,#0284c7,#075985);border-color:#7dd3fc;box-shadow:0 0 14px rgba(56,189,248,.48);}',
      '.boz-foot{display:flex;align-items:center;justify-content:space-around;padding-top:8px;border-top:1px solid rgba(255,255,255,.09);}',
      // === 7. Polarity (#vst-polarity) ===
      '#vst-polarity{top:110px;left:22px;width:320px;max-width:94vw;background:linear-gradient(180deg,#1f232b,#15181e);border:1.5px solid #3c4454;}',
      '#vst-polarity .lvst-hdr{background:linear-gradient(180deg,#282d38,#1b1f27);border-bottom:1px solid #0e1015;}',
      '.pol-body{padding:10px;}',
      '.pol-scope{border-radius:6px;overflow:hidden;border:1px solid #2e3748;background:#0a0d12;margin-bottom:9px;}',
      '.pol-scope canvas{display:block;width:100%;height:78px;}',
      '.pol-btns{display:grid;grid-template-columns:1fr 1fr;gap:6px;}',
      '.pol-b{background:linear-gradient(180deg,#2c3240,#1c202a);border:1.5px solid #414a5c;color:#cbd5e1;border-radius:6px;padding:9px 6px;font-size:10px;font-weight:800;cursor:pointer;}',
      '.pol-b.on{background:linear-gradient(180deg,#e11d48,#9f1239);border-color:#fda4af;color:#fff;box-shadow:0 0 12px rgba(244,63,94,.48);}',
      '.pol-b.cyn.on{background:linear-gradient(180deg,#0284c7,#075985);border-color:#7dd3fc;box-shadow:0 0 12px rgba(56,189,248,.45);}',
      // === 8. BlueLab BL-Precedence (#vst-precedence) ===
      '#vst-precedence{top:116px;left:20px;width:340px;max-width:94vw;background:linear-gradient(180deg,#121c2e,#0b1220);border:1.5px solid #24476e;}',
      '#vst-precedence .lvst-hdr{background:linear-gradient(180deg,#182740,#0f1a2d);border-bottom:1px solid #080e19;}',
      '.pr-body{padding:10px;}',
      '.pr-stage{border-radius:7px;overflow:hidden;border:1.5px solid #1e3a5f;background:#060c16;margin-bottom:10px;}',
      '.pr-stage canvas{display:block;width:100%;height:126px;cursor:crosshair;touch-action:none;}'
    ].join('\n');
    (document.head || document.documentElement).appendChild(st);

    // --- State & Persistence ---
    var CUSTOM_KEY = 'lander_custom_pan_spots_v1';
    function loadCustomMap(){
      var map = {};
      try{
        var arr = JSON.parse(localStorage.getItem(CUSTOM_KEY) || '[]');
        if(Array.isArray(arr)){ arr.forEach(function(it){ if(it && it.id) map[it.id] = it.cfg; }); }
      }catch(_){}
      return map;
    }
    function saveCustomSpot(id, cfg){
      var map = loadCustomMap();
      map[id] = JSON.parse(JSON.stringify(cfg));
      var out = Object.keys(map).map(function(k){ return {id:k, cfg:map[k]}; });
      try{ localStorage.setItem(CUSTOM_KEY, JSON.stringify(out)); }catch(_){}
    }
    function resetCustomSpot(id){
      var map = loadCustomMap();
      delete map[id];
      var out = Object.keys(map).map(function(k){ return {id:k, cfg:map[k]}; });
      try{ localStorage.setItem(CUSTOM_KEY, JSON.stringify(out)); }catch(_){}
    }

    var liveCfg = window.__landerParsePanCfg();
    var currentSpotId = (typeof P === 'object' && P && P._panPresetId) ? P._panPresetId : 'off';
    var topZ = 99999999;

    function bringFront(win){
      if(!win) return;
      topZ += 1;
      win.style.zIndex = String(topZ);
    }

    function commitLive(skipEditorRebuild){
      try{
        if(typeof P === 'object' && P){
          P._panPresetId = currentSpotId;
          P._panRackJson = JSON.stringify(liveCfg);
        }
        if(typeof C === 'object' && C && typeof C.update === 'function'){ C.update(); }
        if(typeof window.__landerReportStealthRects === 'function'){ setTimeout(window.__landerReportStealthRects, 20); }
        syncAllPluginUIs();
        syncPluginTabSwitches();
        if(!skipEditorRebuild && document.getElementById('vst-spot-editor') && document.getElementById('vst-spot-editor').classList.contains('on')){
          updateSpotEditorValues();
        }
      }catch(_){}
    }

    function mkWinDrag(win, hdr){
      if(!win || !hdr) return;
      win.addEventListener('pointerdown', function(){ bringFront(win); }, {passive:true});
      var dragging = false, sx = 0, sy = 0, ox = 0, oy = 0;
      hdr.addEventListener('pointerdown', function(e){
        if(e.target && e.target.closest && e.target.closest('button,input,select')) return;
        dragging = true; bringFront(win);
        var r = win.getBoundingClientRect();
        sx = e.clientX; sy = e.clientY; ox = r.left; oy = r.top;
        try{ hdr.setPointerCapture(e.pointerId); }catch(_){}
        e.preventDefault();
      });
      hdr.addEventListener('pointermove', function(e){
        if(!dragging) return;
        var vw = window.innerWidth || 400, vh = window.innerHeight || 700;
        var nx = Math.max(4, Math.min(vw - 90, ox + (e.clientX - sx)));
        var ny = Math.max(24, Math.min(vh - 60, oy + (e.clientY - sy)));
        win.style.left = nx + 'px'; win.style.top = ny + 'px'; win.style.right = 'auto'; win.style.transform = 'none';
      });
      hdr.addEventListener('pointerup', function(){
        if(!dragging) return; dragging = false;
        if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
      });
      hdr.addEventListener('pointercancel', function(){ dragging = false; });
    }

    function clampWinIntoView(win){
      if(!win) return;
      var vw = window.innerWidth || 400, vh = window.innerHeight || 700;
      var r = win.getBoundingClientRect();
      var w = r.width || 330, h = r.height || 260;
      var nx = Math.max(6, Math.min(vw - Math.min(w, vw - 12) - 6, r.left || 14));
      var ny = Math.max(36, Math.min(vh - Math.min(h, vh - 48) - 8, r.top || 64));
      win.style.left = nx + 'px'; win.style.top = ny + 'px';
    }

    // --- Studio Rotary Knob Factory (SVG Hardware Dial + Touch Vertical Drag + Double-Tap Reset) ---
    var knobRegistry = {};
    function createKnob(opts){
      // opts: { id, label, min, max, def, step, accent, size, fmt, get, set }
      var wrap = document.createElement('div');
      wrap.className = 'sk-wrap';
      var lbl = document.createElement('div');
      lbl.className = 'sk-lbl'; lbl.textContent = opts.label;
      var dial = document.createElement('div');
      dial.className = 'sk-dial' + (opts.size ? (' ' + opts.size) : '');
      dial.id = opts.id;
      var valEl = document.createElement('div');
      valEl.className = 'sk-val'; valEl.id = opts.id + '-v';

      var accent = opts.accent || '#38bdf8';
      var gid = 'kgrad_' + opts.id.replace(/[^a-zA-Z0-9_]/g, '');
      dial.innerHTML =
        '<svg viewBox="0 0 64 64">' +
          '<defs>' +
            '<radialGradient id="' + gid + '" cx="38%" cy="28%" r="72%">' +
              '<stop offset="0%" stop-color="#586170"/>' +
              '<stop offset="52%" stop-color="#2b3038"/>' +
              '<stop offset="100%" stop-color="#14171c"/>' +
            '</radialGradient>' +
          '</defs>' +
          '<circle cx="32" cy="32" r="27" fill="none" stroke="rgba(255,255,255,0.12)" stroke-width="3.5" stroke-dasharray="127.2 170" stroke-linecap="round" transform="rotate(135 32 32)"/>' +
          '<circle class="sk-arc" cx="32" cy="32" r="27" fill="none" stroke="' + accent + '" stroke-width="3.8" stroke-dasharray="0 170" stroke-linecap="round" transform="rotate(135 32 32)"/>' +
          '<circle cx="32" cy="32" r="22" fill="#0d0f13" stroke="rgba(255,255,255,0.14)" stroke-width="1"/>' +
          '<circle cx="32" cy="32" r="19.5" fill="url(#' + gid + ')" stroke="rgba(255,255,255,0.22)" stroke-width="0.9"/>' +
          '<g class="sk-ptr" transform="rotate(-135 32 32)">' +
            '<line x1="32" y1="14.5" x2="32" y2="23.5" stroke="' + accent + '" stroke-width="2.6" stroke-linecap="round"/>' +
          '</g>' +
        '</svg>';

      wrap.appendChild(lbl);
      wrap.appendChild(dial);
      wrap.appendChild(valEl);

      var arcEl = dial.querySelector('.sk-arc');
      var ptrEl = dial.querySelector('.sk-ptr');
      var ARC_LEN = 127.23; // 270 deg of r=27

      function renderVal(v){
        var cl = Math.max(opts.min, Math.min(opts.max, isFinite(v) ? v : opts.def));
        var norm = (cl - opts.min) / Math.max(1e-6, opts.max - opts.min);
        var deg = -135 + norm * 270;
        if(ptrEl) ptrEl.setAttribute('transform', 'rotate(' + deg.toFixed(1) + ' 32 32)');
        if(arcEl){
          if(opts.bipolar){
            var mid = (0 - opts.min) / Math.max(1e-6, opts.max - opts.min);
            var a0 = Math.min(mid, norm) * ARC_LEN;
            var aLen = Math.abs(norm - mid) * ARC_LEN;
            arcEl.setAttribute('stroke-dasharray', aLen.toFixed(1) + ' 170');
            arcEl.setAttribute('stroke-dashoffset', (-a0).toFixed(1));
          }else{
            arcEl.setAttribute('stroke-dasharray', (norm * ARC_LEN).toFixed(1) + ' 170');
            arcEl.setAttribute('stroke-dashoffset', '0');
          }
        }
        valEl.textContent = opts.fmt ? opts.fmt(cl) : cl.toFixed(1);
      }

      var dragging = false, sy = 0, sv = 0, lastTap = 0;
      dial.addEventListener('pointerdown', function(e){
        var now = Date.now();
        if(now - lastTap < 310){
          lastTap = 0;
          opts.set(opts.def);
          renderVal(opts.def);
          commitLive();
          e.preventDefault();
          return;
        }
        lastTap = now;
        dragging = true; sy = e.clientY; sv = opts.get();
        try{ dial.setPointerCapture(e.pointerId); }catch(_){}
        e.preventDefault();
      });
      dial.addEventListener('pointermove', function(e){
        if(!dragging) return;
        var span = opts.max - opts.min;
        var delta = ((sy - e.clientY) / 140) * span;
        var nv = Math.max(opts.min, Math.min(opts.max, sv + delta));
        if(opts.step){ nv = Math.round(nv / opts.step) * opts.step; }
        opts.set(nv);
        renderVal(nv);
        commitLive();
      });
      dial.addEventListener('pointerup', function(){ dragging = false; });
      dial.addEventListener('pointercancel', function(){ dragging = false; });

      knobRegistry[opts.id] = { render: function(){ renderVal(opts.get()); } };
      renderVal(opts.get());
      return wrap;
    }

    function refreshAllKnobs(){
      Object.keys(knobRegistry).forEach(function(k){ knobRegistry[k].render(); });
    }

    // Helper: HiDPI Retina canvas setup
    function prepCanvas(cv, cssW, cssH){
      var dpr = Math.min(2, window.devicePixelRatio || 1);
      var tw = Math.round(cssW * dpr), th = Math.round(cssH * dpr);
      if(cv.width !== tw || cv.height !== th){ cv.width = tw; cv.height = th; }
      var ctx = cv.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      return ctx;
    }

    // =========================================================================
    // 1. IEM StereoEncoder (#vst-stereoenc) — Authentic IEM Plug-in Suite UI
    // =========================================================================
    var eSE = document.createElement('div'); eSE.id = 'vst-stereoenc'; eSE.className = 'lvst';
    eSE.innerHTML =
      '<div class="lvst-hdr" id="se-drg">' +
        '<div class="lvst-hdr-l"><span class="iem-logo">IEM</span><span class="iem-title">StereoEncoder</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="iem-pill on" id="se-sn3d" type="button">SN3D</button>' +
          '<button class="lvst-pwr" id="se-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="se-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="iem-body">' +
        '<div class="iem-canvas-box"><canvas id="se-cv"></canvas></div>' +
        '<div class="sk-row" id="se-knobs"></div>' +
      '</div>';
    document.body.appendChild(eSE);
    mkWinDrag(eSE, document.getElementById('se-drg'));

    var seKnobBox = document.getElementById('se-knobs');
    seKnobBox.appendChild(createKnob({ id:'se-az', label:'Azimuth', min:-180, max:180, def:0, step:0.1, bipolar:true, accent:'#f59e0b', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.az||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.az=v;} }));
    seKnobBox.appendChild(createKnob({ id:'se-el', label:'Elevation', min:-90, max:90, def:0, step:0.1, bipolar:true, accent:'#38bdf8', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.el||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.el=v;} }));
    seKnobBox.appendChild(createKnob({ id:'se-rl', label:'Roll', min:-180, max:180, def:0, step:0.1, bipolar:true, accent:'#c084fc', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.roll||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.roll=v;} }));
    seKnobBox.appendChild(createKnob({ id:'se-wd', label:'Width', min:-360, max:360, def:0, step:0.1, bipolar:true, accent:'#2dd4bf', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.width||0;}, set:function(v){liveCfg.stereoEnc.on=true;liveCfg.stereoEnc.width=v;} }));

    document.getElementById('se-pwr').onclick = function(){ liveCfg.stereoEnc.on = !liveCfg.stereoEnc.on; commitLive(); };
    document.getElementById('se-sn3d').onclick = function(){ liveCfg.stereoEnc.sn3d = (liveCfg.stereoEnc.sn3d === false); commitLive(); };
    document.getElementById('se-cls').onclick = function(){ closePluginWindow('stereoEnc'); };

    function drawSE(){
      var cv = document.getElementById('se-cv'); if(!cv) return;
      var w = 334, h = 152;
      var g = prepCanvas(cv, w, h);
      // Background gradient (authentic IEM dark panner plane)
      var bg = g.createLinearGradient(0, 0, 0, h);
      bg.addColorStop(0, '#181c22'); bg.addColorStop(0.5, '#111419'); bg.addColorStop(1, '#181c22');
      g.fillStyle = bg; g.fillRect(0, 0, w, h);

      var padX = 24, padY = 16, gw = w - padX*2, gh = h - padY*2;
      // Spherical equirectangular / Hammer-style graticule
      g.strokeStyle = 'rgba(148,163,184,0.16)'; g.lineWidth = 1;
      for(var az = -180; az <= 180; az += 45){
        var x = padX + ((180 - az) / 360) * gw;
        g.beginPath(); g.moveTo(x, padY); g.lineTo(x, padY + gh); g.stroke();
      }
      for(var el = -90; el <= 90; el += 30){
        var y = padY + ((90 - el) / 180) * gh;
        g.beginPath(); g.moveTo(padX, y); g.lineTo(padX + gw, y); g.stroke();
      }
      // Center horizon & front meridian highlighted
      g.strokeStyle = 'rgba(245,158,11,0.34)'; g.lineWidth = 1.2;
      g.beginPath(); g.moveTo(padX, padY + gh/2); g.lineTo(padX + gw, padY + gh/2); g.stroke();
      g.beginPath(); g.moveTo(padX + gw/2, padY); g.lineTo(padX + gw/2, padY + gh); g.stroke();

      // Axis degree labels
      g.fillStyle = '#64748b'; g.font = 'bold 8.5px monospace'; g.textAlign = 'center';
      [['+180°',-180],['+90° L',-90],['0° FRONT',0],['-90° R',90],['-180°',180]].forEach(function(it){
        var x = padX + ((it[1] + 180) / 360) * gw;
        g.fillText(it[0], x, h - 4);
      });
      g.textAlign = 'left';
      g.fillText('+90°', 3, padY + 6); g.fillText('0°', 6, padY + gh/2 + 3); g.fillText('-90°', 3, padY + gh);

      var se = liveCfg.stereoEnc;
      var az0 = Number(se.az) || 0, el0 = Number(se.el) || 0, rl0 = (Number(se.roll) || 0) * Math.PI / 180, hw = (Number(se.width) || 0) * 0.5;
      var wrapAz = function(a){ var r = ((a + 180) % 360 + 360) % 360 - 180; return r; };
      var toXY = function(azD, elD){
        var nx = padX + ((180 - wrapAz(azD)) / 360) * gw;
        var ny = padY + ((90 - Math.max(-90, Math.min(90, elD))) / 180) * gh;
        return [nx, ny];
      };
      var pC = toXY(az0, el0);
      var pL = toXY(az0 + hw * Math.cos(rl0), el0 + hw * Math.sin(rl0));
      var pR = toXY(az0 - hw * Math.cos(rl0), el0 - hw * Math.sin(rl0));

      // Stereo span connector
      if(Math.abs(pL[0] - pR[0]) < gw * 0.72){
        g.strokeStyle = 'rgba(255,255,255,0.28)'; g.lineWidth = 1.6;
        g.beginPath(); g.moveTo(pL[0], pL[1]); g.lineTo(pC[0], pC[1]); g.lineTo(pR[0], pR[1]); g.stroke();
      }
      // Plot L (cyan), R (amber), Center (white-gold)
      var drawNode = function(pt, col, txt, rad){
        g.save();
        g.shadowColor = col; g.shadowBlur = 10;
        g.fillStyle = col; g.beginPath(); g.arc(pt[0], pt[1], rad, 0, Math.PI*2); g.fill();
        g.restore();
        g.strokeStyle = '#0f172a'; g.lineWidth = 1.5; g.stroke();
        if(txt){ g.fillStyle = '#090d12'; g.font = 'bold 8.5px sans-serif'; g.textAlign = 'center'; g.fillText(txt, pt[0], pt[1] + 3); }
      };
      drawNode(pL, '#2dd4bf', 'L', 7.5);
      drawNode(pR, '#f59e0b', 'R', 7.5);
      drawNode(pC, '#f8fafc', '', 4.5);
    }

    var seCv = document.getElementById('se-cv'), seDrag = false;
    function sePick(e){
      var r = seCv.getBoundingClientRect();
      var padX = (24 / 334) * r.width, padY = (16 / 152) * r.height;
      var nx = Math.max(0, Math.min(1, (e.clientX - r.left - padX) / Math.max(1, r.width - padX*2)));
      var ny = Math.max(0, Math.min(1, (e.clientY - r.top - padY) / Math.max(1, r.height - padY*2)));
      liveCfg.stereoEnc.on = true;
      liveCfg.stereoEnc.az = Math.round((180 - nx * 360) * 10) / 10;
      liveCfg.stereoEnc.el = Math.round((90 - ny * 180) * 10) / 10;
      commitLive();
    }
    seCv.addEventListener('pointerdown', function(e){ seDrag = true; try{seCv.setPointerCapture(e.pointerId);}catch(_){} sePick(e); e.preventDefault(); });
    seCv.addEventListener('pointermove', function(e){ if(seDrag) sePick(e); });
    seCv.addEventListener('pointerup', function(){ seDrag = false; });

    // =========================================================================
    // 2. Klanghelm VUMT deluxe (#vst-vumt) — Authentic Vintage Analog Dual VU
    // =========================================================================
    var eVU = document.createElement('div'); eVU.id = 'vst-vumt'; eVU.className = 'lvst';
    eVU.innerHTML =
      '<div class="lvst-hdr" id="vu-drg">' +
        '<div class="lvst-hdr-l"><span class="vu-brand">KLANGHELM</span><span class="vu-sub">VUMT deluxe</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="vu-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="vu-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="vu-body">' +
        '<div class="vu-bezel"><canvas id="vu-cv"></canvas></div>' +
        '<div class="sk-row" id="vu-knobs"></div>' +
        '<div class="vu-btns">' +
          '<button class="vu-hw" id="vu-polL" type="button">Ø LEFT</button>' +
          '<button class="vu-hw" id="vu-polR" type="button">Ø RIGHT</button>' +
          '<button class="vu-hw grn" id="vu-lnk" type="button">LINK</button>' +
          '<button class="vu-hw" id="vu-swp" type="button">L↔R SWAP</button>' +
          '<button class="vu-hw" id="vu-mono" type="button">MONO</button>' +
          '<button class="vu-hw" id="vu-side" type="button">DIFF</button>' +
          '<button class="vu-hw" id="vu-sl" type="button">SOLO L</button>' +
          '<button class="vu-hw" id="vu-sr" type="button">SOLO R</button>' +
        '</div>' +
      '</div>';
    document.body.appendChild(eVU);
    mkWinDrag(eVU, document.getElementById('vu-drg'));

    var vuKnobBox = document.getElementById('vu-knobs');
    vuKnobBox.appendChild(createKnob({ id:'vu-tl', label:'Trim L', min:-24, max:24, def:0, step:0.1, bipolar:true, accent:'#f59e0b', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' dB';}, get:function(){return liveCfg.vumt.trimL||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimL=v;if(liveCfg.vumt.link)liveCfg.vumt.trimR=v;} }));
    vuKnobBox.appendChild(createKnob({ id:'vu-tr', label:'Trim R', min:-24, max:24, def:0, step:0.1, bipolar:true, accent:'#f59e0b', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' dB';}, get:function(){return liveCfg.vumt.trimR||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimR=v;if(liveCfg.vumt.link)liveCfg.vumt.trimL=v;} }));
    vuKnobBox.appendChild(createKnob({ id:'vu-tm', label:'Mid Trim', min:-24, max:24, def:0, step:0.1, bipolar:true, accent:'#e5d7b8', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' dB';}, get:function(){return liveCfg.vumt.trimMid||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimMid=v;} }));
    vuKnobBox.appendChild(createKnob({ id:'vu-ts', label:'Side Trim', min:-24, max:24, def:0, step:0.1, bipolar:true, accent:'#e5d7b8', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' dB';}, get:function(){return liveCfg.vumt.trimSide||0;}, set:function(v){liveCfg.vumt.on=true;liveCfg.vumt.trimSide=v;} }));

    document.getElementById('vu-pwr').onclick = function(){ liveCfg.vumt.on = !liveCfg.vumt.on; commitLive(); };
    document.getElementById('vu-cls').onclick = function(){ closePluginWindow('vumt'); };
    document.getElementById('vu-polL').onclick = function(){ liveCfg.vumt.on=true; liveCfg.vumt.polL=!liveCfg.vumt.polL; commitLive(); };
    document.getElementById('vu-polR').onclick = function(){ liveCfg.vumt.on=true; liveCfg.vumt.polR=!liveCfg.vumt.polR; commitLive(); };
    document.getElementById('vu-lnk').onclick = function(){ liveCfg.vumt.link=!liveCfg.vumt.link; commitLive(); };
    var setVuMon = function(m){ liveCfg.vumt.on=true; liveCfg.vumt.monitor = (liveCfg.vumt.monitor === m) ? 'stereo' : m; commitLive(); };
    document.getElementById('vu-swp').onclick = function(){ setVuMon('swap'); };
    document.getElementById('vu-mono').onclick = function(){ setVuMon('mono'); };
    document.getElementById('vu-side').onclick = function(){ setVuMon('side'); };
    document.getElementById('vu-sl').onclick = function(){ setVuMon('left'); };
    document.getElementById('vu-sr').onclick = function(){ setVuMon('right'); };

    var vuNeedL = -22, vuNeedR = -22;
    function drawVUMeters(dbIn, pkIn){
      var cv = document.getElementById('vu-cv'); if(!cv) return;
      var w = 328, h = 108;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#090a0d'; g.fillRect(0, 0, w, h);

      var v = liveCfg.vumt;
      var baseDb = isFinite(dbIn) ? Math.max(-24, Math.min(3, dbIn + 14)) : -22;
      var targetL = Math.max(-22, Math.min(3.2, baseDb + (v.on ? (v.trimL||0)*0.45 : 0)));
      var targetR = Math.max(-22, Math.min(3.2, baseDb + (v.on ? (v.trimR||0)*0.45 : 0)));
      vuNeedL += (targetL - vuNeedL) * 0.45;
      vuNeedR += (targetR - vuNeedR) * 0.45;

      var drawOne = function(ox, mw, valDb, tag, pol){
        // Warm vintage tungsten backlit ivory paper dial
        var cx = ox + mw / 2, py = h + 12, rad = 84;
        var grd = g.createRadialGradient(cx, 32, 8, cx, 54, mw * 0.72);
        grd.addColorStop(0, '#fbf1d6');
        grd.addColorStop(0.65, '#ead8ae');
        grd.addColorStop(1, '#c2aa77');
        g.fillStyle = grd;
        g.beginPath(); g.roundRect ? g.roundRect(ox, 2, mw, h - 4, 4) : g.rect(ox, 2, mw, h - 4); g.fill();
        g.strokeStyle = '#30281c'; g.lineWidth = 1.5; g.stroke();

        // Scale arc (-20..0 black, 0..+3 crimson)
        var dbToAng = function(db){
          var n = (Math.max(-22, Math.min(3.2, db)) + 22) / 25.2;
          return (-132 + n * 84) * Math.PI / 180;
        };
        g.strokeStyle = '#1f1b16'; g.lineWidth = 1.6;
        g.beginPath(); g.arc(cx, py, rad, dbToAng(-20), dbToAng(0)); g.stroke();
        g.strokeStyle = '#b91c1c'; g.lineWidth = 3.0;
        g.beginPath(); g.arc(cx, py, rad, dbToAng(0), dbToAng(3)); g.stroke();

        // Calibrated ticks & numbers
        var ticks = [-20,-10,-7,-5,-3,0,2,3];
        g.font = 'bold 7.5px Georgia, serif'; g.textAlign = 'center';
        ticks.forEach(function(td){
          var a = dbToAng(td);
          var x1 = cx + Math.cos(a) * (rad - 5), y1 = py + Math.sin(a) * (rad - 5);
          var x2 = cx + Math.cos(a) * (rad + 3), y2 = py + Math.sin(a) * (rad + 3);
          g.strokeStyle = td > 0 ? '#b91c1c' : '#1f1b16'; g.lineWidth = td === 0 ? 1.8 : 1.1;
          g.beginPath(); g.moveTo(x1, y1); g.lineTo(x2, y2); g.stroke();
          var lx = cx + Math.cos(a) * (rad + 11), ly = py + Math.sin(a) * (rad + 11) + 2;
          g.fillStyle = td > 0 ? '#b91c1c' : '#1f1b16';
          g.fillText(td > 0 ? ('+' + td) : String(Math.abs(td)), lx, ly);
        });

        // Vintage VU + Channel + Polarity silkscreen
        g.fillStyle = '#29231b'; g.font = 'bold 14px Georgia, serif'; g.textAlign = 'center';
        g.fillText('VU', cx, 66);
        g.font = 'bold 8px sans-serif'; g.fillStyle = '#5c4e38';
        g.fillText(tag + (pol ? ' · Ø180°' : ''), cx, 80);

        // Peak LED top-right of meter
        var hot = valDb > 0.2 || (pkIn && pkIn > 0.92);
        g.fillStyle = hot ? '#ef4444' : '#4a1c1c';
        g.beginPath(); g.arc(ox + mw - 11, 13, 3.6, 0, Math.PI*2); g.fill();
        if(hot){
          g.save(); g.shadowColor = '#ef4444'; g.shadowBlur = 8; g.fillStyle = '#fca5a5';
          g.beginPath(); g.arc(ox + mw - 11, 13, 2, 0, Math.PI*2); g.fill(); g.restore();
        }

        // Physical damped black needle + drop shadow
        var na = dbToAng(valDb);
        var nx = cx + Math.cos(na) * (rad + 5), ny = py + Math.sin(na) * (rad + 5);
        g.strokeStyle = 'rgba(0,0,0,0.22)'; g.lineWidth = 2.4;
        g.beginPath(); g.moveTo(cx + 2, py); g.lineTo(nx + 2, ny + 2); g.stroke();
        g.strokeStyle = '#111111'; g.lineWidth = 1.8;
        g.beginPath(); g.moveTo(cx, py); g.lineTo(nx, ny); g.stroke();

        // Bottom bezel brass cap
        g.fillStyle = '#18181b';
        g.beginPath(); g.arc(cx, h - 2, 11, Math.PI, 0); g.fill();
      };

      drawOne(2, 160, vuNeedL, 'LEFT', !!v.polL);
      drawOne(166, 160, vuNeedR, 'RIGHT', !!v.polR);
    }
    window.__landerTickVumtNeedles = function(db, pk){
      if(eVU.classList.contains('on')) drawVUMeters(db, pk);
    };

    // =========================================================================
    // 3. Image-Line Effector (#vst-effector) — Authentic FL Studio Effector UI
    // =========================================================================
    var EF_MODES = ['DISTORTION','LO-FI','FLANGING','PHASING','FILTER','DELAY','REVERB','STEREO','TRANS','GRAIN','VOX','RING'];
    var eEF = document.createElement('div'); eEF.id = 'vst-effector'; eEF.className = 'lvst';
    eEF.innerHTML =
      '<div class="lvst-hdr" id="ef-drg">' +
        '<div class="lvst-hdr-l"><span class="ef-title">EFFECTOR</span><span style="font-size:8.5px;color:#7dd3fc;font-weight:700;">IMAGE-LINE</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="ef-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="ef-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="ef-body">' +
        '<div class="ef-main">' +
          '<div class="ef-pads" id="ef-pads"></div>' +
          '<div class="ef-xy-box"><canvas id="ef-cv"></canvas></div>' +
        '</div>' +
        '<div class="ef-bot">' +
          '<button class="ef-byp" id="ef-byp" type="button">BYPASS</button>' +
          '<div class="sk-row" id="ef-knobs"></div>' +
        '</div>' +
      '</div>';
    document.body.appendChild(eEF);
    mkWinDrag(eEF, document.getElementById('ef-drg'));

    var efPads = document.getElementById('ef-pads');
    EF_MODES.forEach(function(nm, idx){
      var b = document.createElement('button');
      b.type = 'button'; b.className = 'ef-pad'; b.textContent = nm; b.setAttribute('data-m', String(idx));
      b.onclick = function(){ liveCfg.effector.on = true; liveCfg.effector.bypass = false; liveCfg.effector.mode = idx; commitLive(); };
      efPads.appendChild(b);
    });
    var efKnobBox = document.getElementById('ef-knobs');
    efKnobBox.appendChild(createKnob({ id:'ef-mix', label:'Dry/Wet', size:'sm', min:0, max:100, def:100, step:1, accent:'#38bdf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return Math.round((liveCfg.effector.mix!==undefined?liveCfg.effector.mix:1)*100);}, set:function(v){liveCfg.effector.on=true;liveCfg.effector.mix=v/100;} }));

    document.getElementById('ef-pwr').onclick = function(){ liveCfg.effector.on = !liveCfg.effector.on; commitLive(); };
    document.getElementById('ef-byp').onclick = function(){ liveCfg.effector.on = true; liveCfg.effector.bypass = !liveCfg.effector.bypass; commitLive(); };
    document.getElementById('ef-cls').onclick = function(){ closePluginWindow('effector'); };

    function drawEF(){
      var cv = document.getElementById('ef-cv'); if(!cv) return;
      var w = 200, h = 152;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#081016'; g.fillRect(0, 0, w, h);
      g.strokeStyle = 'rgba(56,189,248,0.14)'; g.lineWidth = 1;
      for(var i = 1; i < 8; i++){
        g.beginPath(); g.moveTo(w*i/8, 0); g.lineTo(w*i/8, h); g.stroke();
        g.beginPath(); g.moveTo(0, h*i/8); g.lineTo(w, h*i/8); g.stroke();
      }
      g.strokeStyle = 'rgba(56,189,248,0.3)';
      g.beginPath(); g.moveTo(w/2, 0); g.lineTo(w/2, h); g.moveTo(0, h/2); g.lineTo(w, h/2); g.stroke();

      var ef = liveCfg.effector;
      var ex = Math.max(0, Math.min(1, Number(ef.x!==undefined?ef.x:0.5)));
      var ey = Math.max(0, Math.min(1, Number(ef.y!==undefined?ef.y:0.5)));
      var px = ex * w, py = (1 - ey) * h;
      var col = ef.bypass ? '#64748b' : '#38bdf8';

      // Neon radial glow under cursor
      var rg = g.createRadialGradient(px, py, 2, px, py, 46);
      rg.addColorStop(0, ef.bypass ? 'rgba(148,163,184,0.35)' : 'rgba(56,189,248,0.52)');
      rg.addColorStop(1, 'rgba(56,189,248,0)');
      g.fillStyle = rg; g.fillRect(0, 0, w, h);

      // Laser crosshair
      g.strokeStyle = col; g.lineWidth = 1.2;
      g.beginPath(); g.moveTo(px, 0); g.lineTo(px, h); g.moveTo(0, py); g.lineTo(w, py); g.stroke();

      g.fillStyle = '#fff'; g.beginPath(); g.arc(px, py, 6, 0, Math.PI*2); g.fill();
      g.strokeStyle = col; g.lineWidth = 2.5; g.stroke();

      // Mode & XY readout overlay
      var mIdx = (ef.mode !== undefined) ? Number(ef.mode) : 7;
      g.fillStyle = 'rgba(224,242,254,0.85)'; g.font = 'bold 9px monospace'; g.textAlign = 'left';
      g.fillText((EF_MODES[mIdx] || 'STEREO') + (ef.bypass ? ' [BYP]' : ''), 6, 13);
      g.textAlign = 'right';
      g.fillText('X ' + ex.toFixed(2) + '  Y ' + ey.toFixed(2), w - 6, h - 6);
    }

    var efCv = document.getElementById('ef-cv'), efDrag = false;
    function efPick(e){
      var r = efCv.getBoundingClientRect();
      liveCfg.effector.on = true;
      liveCfg.effector.bypass = false;
      liveCfg.effector.x = Math.round(Math.max(0, Math.min(1, (e.clientX - r.left) / r.width)) * 1000) / 1000;
      liveCfg.effector.y = Math.round(Math.max(0, Math.min(1, 1 - (e.clientY - r.top) / r.height)) * 1000) / 1000;
      commitLive();
    }
    efCv.addEventListener('pointerdown', function(e){ efDrag = true; try{efCv.setPointerCapture(e.pointerId);}catch(_){} efPick(e); e.preventDefault(); });
    efCv.addEventListener('pointermove', function(e){ if(efDrag) efPick(e); });
    efCv.addEventListener('pointerup', function(){ efDrag = false; });

    // =========================================================================
    // 4. Venn Audio QuickHaas (#vst-quickhaas) — Authentic Venn Audio UI
    // =========================================================================
    var eQH = document.createElement('div'); eQH.id = 'vst-quickhaas'; eQH.className = 'lvst';
    eQH.innerHTML =
      '<div class="lvst-hdr" id="qh-drg">' +
        '<div class="lvst-hdr-l"><span style="font-size:9px;font-weight:900;color:#2dd4bf;letter-spacing:1.2px;">VENN AUDIO</span><span style="font-size:11.5px;font-weight:700;color:#f8fafc;">QuickHaas</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="qh-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="qh-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="qh-body">' +
        '<div class="qh-vis"><canvas id="qh-cv"></canvas></div>' +
        '<div class="sk-row" id="qh-knobs"></div>' +
        '<div class="qh-modes">' +
          '<button class="qh-m" data-st="0" type="button">STD L/R</button>' +
          '<button class="qh-m" data-st="1" type="button">DELAY L</button>' +
          '<button class="qh-m" data-st="2" type="button">DELAY R</button>' +
          '<button class="qh-m" data-st="3" type="button">M/S PHASE</button>' +
        '</div>' +
      '</div>';
    document.body.appendChild(eQH);
    mkWinDrag(eQH, document.getElementById('qh-drg'));

    var qhKnobBox = document.getElementById('qh-knobs');
    qhKnobBox.appendChild(createKnob({ id:'qh-ms', label:'Haas Delay', size:'lg', min:-20, max:20, def:0, step:0.1, bipolar:true, accent:'#2dd4bf', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' ms';}, get:function(){return liveCfg.quickHaas.ms||0;}, set:function(v){liveCfg.quickHaas.on=true;liveCfg.quickHaas.ms=v;} }));
    eQH.querySelectorAll('.qh-m').forEach(function(b){
      b.onclick = function(){ liveCfg.quickHaas.on = true; liveCfg.quickHaas.stereoType = Number(b.getAttribute('data-st')) || 0; commitLive(); };
    });
    document.getElementById('qh-pwr').onclick = function(){ liveCfg.quickHaas.on = !liveCfg.quickHaas.on; commitLive(); };
    document.getElementById('qh-cls').onclick = function(){ closePluginWindow('quickHaas'); };

    function drawQH(){
      var cv = document.getElementById('qh-cv'); if(!cv) return;
      var w = 316, h = 66;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#0b1015'; g.fillRect(0, 0, w, h);
      var qh = liveCfg.quickHaas, ms = Number(qh.ms) || 0, st = Number(qh.stereoType) || 0;
      var lMs = (st === 1) ? Math.abs(ms) : ((st === 0 || st === 3) && ms > 0 ? ms : 0);
      var rMs = (st === 2) ? Math.abs(ms) : ((st === 0 || st === 3) && ms < 0 ? Math.abs(ms) : 0);
      // Grid ruler
      g.strokeStyle = 'rgba(45,212,191,0.14)'; g.lineWidth = 1;
      for(var m = 0; m <= 20; m += 5){
        var gx = 32 + (m / 20) * (w - 50);
        g.beginPath(); g.moveTo(gx, 8); g.lineTo(gx, h - 14); g.stroke();
        g.fillStyle = '#64748b'; g.font = '8px monospace'; g.textAlign = 'center';
        g.fillText(m + 'ms', gx, h - 3);
      }
      var drawBar = function(y, lbl, dMs, col){
        g.fillStyle = '#94a3b8'; g.font = 'bold 9.5px monospace'; g.textAlign = 'left'; g.fillText(lbl, 8, y + 11);
        var x = 32 + (Math.min(20, dMs) / 20) * (w - 50);
        g.fillStyle = 'rgba(255,255,255,0.06)'; g.fillRect(32, y, w - 50, 14);
        g.fillStyle = col; g.fillRect(32, y + 3, Math.max(4, x - 32), 8);
        g.save(); g.shadowColor = col; g.shadowBlur = 8; g.fillStyle = '#fff';
        g.fillRect(x - 2, y, 4, 14); g.restore();
      };
      drawBar(10, 'L', lMs, '#2dd4bf');
      drawBar(32, 'R', rMs, '#f59e0b');
    }

    // =========================================================================
    // 5. GFM Psypan (#vst-psypan) — Authentic Psychoacoustic 360° Head Radar
    // =========================================================================
    var ePP = document.createElement('div'); ePP.id = 'vst-psypan'; ePP.className = 'lvst';
    ePP.innerHTML =
      '<div class="lvst-hdr" id="pp-drg">' +
        '<div class="lvst-hdr-l"><span style="font-size:9px;font-weight:900;color:#60a5fa;letter-spacing:1.2px;">GFM</span><span style="font-size:11.5px;font-weight:700;color:#f8fafc;">Psypan</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="pp-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="pp-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="pp-body">' +
        '<div class="pp-radar"><canvas id="pp-cv"></canvas></div>' +
        '<div class="sk-row" id="pp-knobs"></div>' +
      '</div>';
    document.body.appendChild(ePP);
    mkWinDrag(ePP, document.getElementById('pp-drg'));

    var ppKnobBox = document.getElementById('pp-knobs');
    ppKnobBox.appendChild(createKnob({ id:'pp-pan', label:'Pan', min:0, max:100, def:50, step:0.5, bipolar:false, accent:'#60a5fa', fmt:function(v){var d=Math.round((v-50)*2);return d===0?'C':(d<0?('L '+Math.abs(d)+'%'):('R '+d+'%'));}, get:function(){return (liveCfg.psypan.pan!==undefined?liveCfg.psypan.pan:0.5)*100;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.pan=v/100;} }));
    ppKnobBox.appendChild(createKnob({ id:'pp-wid', label:'Width', min:0, max:100, def:50, step:0.5, accent:'#38bdf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return (liveCfg.psypan.width!==undefined?liveCfg.psypan.width:0.5)*100;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.width=v/100;} }));
    ppKnobBox.appendChild(createKnob({ id:'pp-itd', label:'X-ITD', min:0, max:100, def:50, step:0.5, accent:'#818cf8', fmt:function(v){return (v*0.0072).toFixed(2)+' ms';}, get:function(){return (liveCfg.psypan.xitd!==undefined?liveCfg.psypan.xitd:0.5)*100;}, set:function(v){liveCfg.psypan.on=true;liveCfg.psypan.xitd=v/100;} }));

    document.getElementById('pp-pwr').onclick = function(){ liveCfg.psypan.on = !liveCfg.psypan.on; commitLive(); };
    document.getElementById('pp-cls').onclick = function(){ closePluginWindow('psypan'); };

    function drawPP(){
      var cv = document.getElementById('pp-cv'); if(!cv) return;
      var w = 314, h = 136, cx = w/2, cy = h*0.64, rad = 52;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#090d16'; g.fillRect(0, 0, w, h);
      // Concentric psychoacoustic rings
      g.strokeStyle = 'rgba(96,165,250,0.18)'; g.lineWidth = 1;
      [0.45, 0.75, 1.0].forEach(function(k){ g.beginPath(); g.arc(cx, cy, rad*k, Math.PI, 0); g.stroke(); });
      g.beginPath(); g.moveTo(cx - rad - 16, cy); g.lineTo(cx + rad + 16, cy); g.moveTo(cx, cy - rad - 8); g.lineTo(cx, cy + 16); g.stroke();

      // Top-down listener head silhouette + ears + nose
      g.fillStyle = '#1e293b'; g.strokeStyle = '#60a5fa'; g.lineWidth = 1.4;
      g.beginPath(); g.ellipse(cx, cy, 13, 15, 0, 0, Math.PI*2); g.fill(); g.stroke();
      g.beginPath(); g.moveTo(cx - 4, cy - 14); g.lineTo(cx, cy - 20); g.lineTo(cx + 4, cy - 14); g.fill(); g.stroke();
      g.fillRect(cx - 16, cy - 4, 3, 8); g.fillRect(cx + 13, cy - 4, 3, 8);

      // Source orb on semicircle
      var ps = liveCfg.psypan;
      var pVal = Math.max(0, Math.min(1, Number(ps.pan!==undefined?ps.pan:0.5)));
      var ang = Math.PI + pVal * Math.PI; // PI (L) -> 1.5PI (Front) -> 2PI (R)
      var sx = cx + Math.cos(ang) * rad, sy = cy + Math.sin(ang) * rad;
      // Wavefront rings from source
      g.strokeStyle = 'rgba(96,165,250,0.3)';
      [14, 24].forEach(function(wr){ g.beginPath(); g.arc(sx, sy, wr, 0, Math.PI*2); g.stroke(); });
      g.save(); g.shadowColor = '#60a5fa'; g.shadowBlur = 14;
      g.fillStyle = '#60a5fa'; g.beginPath(); g.arc(sx, sy, 7.5, 0, Math.PI*2); g.fill(); g.restore();
      g.strokeStyle = '#fff'; g.lineWidth = 1.6; g.stroke();

      g.fillStyle = '#94a3b8'; g.font = 'bold 8.5px monospace'; g.textAlign = 'left'; g.fillText('LEFT', 12, cy + 4);
      g.textAlign = 'right'; g.fillText('RIGHT', w - 12, cy + 4);
      g.textAlign = 'center'; g.fillText('ITD ' + ((Math.abs(pVal - 0.5)*2*(ps.xitd||0.5)*0.72)).toFixed(2) + ' ms', cx, h - 8);
    }

    var ppCv = document.getElementById('pp-cv'), ppDrag = false;
    function ppPick(e){
      var r = ppCv.getBoundingClientRect();
      var cx = r.left + r.width/2, cy = r.top + r.height*0.64;
      var dx = e.clientX - cx, dy = Math.min(-2, e.clientY - cy);
      var ang = Math.atan2(dy, dx); // -PI (L) .. -PI/2 (F) .. 0 (R)
      var pVal = Math.max(0, Math.min(1, (ang + Math.PI) / Math.PI));
      liveCfg.psypan.on = true;
      liveCfg.psypan.pan = Math.round(pVal * 200) / 200;
      commitLive();
    }
    ppCv.addEventListener('pointerdown', function(e){ ppDrag = true; try{ppCv.setPointerCapture(e.pointerId);}catch(_){} ppPick(e); e.preventDefault(); });
    ppCv.addEventListener('pointermove', function(e){ if(ppDrag) ppPick(e); });
    ppCv.addEventListener('pointerup', function(){ ppDrag = false; });

    // =========================================================================
    // 6. Boz Digital Labs Panipulator 3 (#vst-panipulator) — Authentic Console
    // =========================================================================
    var ePN = document.createElement('div'); ePN.id = 'vst-panipulator'; ePN.className = 'lvst';
    ePN.innerHTML =
      '<div class="lvst-hdr" id="pn-drg">' +
        '<div class="lvst-hdr-l"><span style="font-size:8.5px;font-weight:900;color:#f59e0b;letter-spacing:1.1px;">BOZ DIGITAL</span><span style="font-size:11.5px;font-weight:800;color:#f8fafc;">PANIPULATOR 3</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="pn-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="pn-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="boz-body">' +
        '<div class="boz-grid">' +
          '<button class="boz-sw" id="pn-mono" type="button">MONO</button>' +
          '<button class="boz-sw blu" id="pn-left" type="button">LEFT</button>' +
          '<button class="boz-sw blu" id="pn-right" type="button">RIGHT</button>' +
          '<button class="boz-sw red" id="pn-diff" type="button">DIFF (L-R)</button>' +
          '<button class="boz-sw" id="pn-swap" type="button">L↔R SWAP</button>' +
          '<button class="boz-sw red" id="pn-pl" type="button">Ø LEFT</button>' +
          '<button class="boz-sw red" id="pn-pr" type="button">Ø RIGHT</button>' +
          '<button class="boz-sw blu" id="pn-st" type="button" style="grid-column:span 2;">STEREO NORMAL</button>' +
        '</div>' +
        '<div class="boz-foot" id="pn-knobs"></div>' +
      '</div>';
    document.body.appendChild(ePN);
    mkWinDrag(ePN, document.getElementById('pn-drg'));

    var pnKnobBox = document.getElementById('pn-knobs');
    pnKnobBox.appendChild(createKnob({ id:'pn-gain', label:'Output Trim', min:-24, max:12, def:0, step:0.5, bipolar:true, accent:'#f59e0b', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+' dB';}, get:function(){return liveCfg.panipulator.outGainDb||0;}, set:function(v){liveCfg.panipulator.on=true;liveCfg.panipulator.outGainDb=v;} }));
    pnKnobBox.appendChild(createKnob({ id:'pn-mix', label:'Mix', min:0, max:100, def:100, step:1, accent:'#38bdf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return liveCfg.panipulator.mix!==undefined?liveCfg.panipulator.mix:100;}, set:function(v){liveCfg.panipulator.on=true;liveCfg.panipulator.mix=v;} }));

    var setPnMode = function(m){
      liveCfg.panipulator.on = true;
      liveCfg.panipulator.mode = (liveCfg.panipulator.mode === m && m !== 'stereo') ? 'stereo' : m;
      liveCfg.panipulator.mono = (liveCfg.panipulator.mode === 'mono');
      commitLive();
    };
    document.getElementById('pn-mono').onclick = function(){ setPnMode('mono'); };
    document.getElementById('pn-left').onclick = function(){ setPnMode('left'); };
    document.getElementById('pn-right').onclick = function(){ setPnMode('right'); };
    document.getElementById('pn-diff').onclick = function(){ setPnMode('diff'); };
    document.getElementById('pn-st').onclick = function(){ liveCfg.panipulator.on=true; liveCfg.panipulator.mode='stereo'; liveCfg.panipulator.mono=false; liveCfg.panipulator.swap=false; liveCfg.panipulator.polL=false; liveCfg.panipulator.polR=false; commitLive(); };
    document.getElementById('pn-swap').onclick = function(){ liveCfg.panipulator.on=true; liveCfg.panipulator.swap=!liveCfg.panipulator.swap; commitLive(); };
    document.getElementById('pn-pl').onclick = function(){ liveCfg.panipulator.on=true; liveCfg.panipulator.polL=!liveCfg.panipulator.polL; commitLive(); };
    document.getElementById('pn-pr').onclick = function(){ liveCfg.panipulator.on=true; liveCfg.panipulator.polR=!liveCfg.panipulator.polR; commitLive(); };
    document.getElementById('pn-pwr').onclick = function(){ liveCfg.panipulator.on = !liveCfg.panipulator.on; commitLive(); };
    document.getElementById('pn-cls').onclick = function(){ closePluginWindow('panipulator'); };

    // =========================================================================
    // 7. Polarity (#vst-polarity) — Authentic Studio Phase Utility + Scope
    // =========================================================================
    var ePL = document.createElement('div'); ePL.id = 'vst-polarity'; ePL.className = 'lvst';
    ePL.innerHTML =
      '<div class="lvst-hdr" id="pl-drg">' +
        '<div class="lvst-hdr-l"><span style="font-size:12px;font-weight:900;color:#fb7185;">Ø</span><span style="font-size:11.5px;font-weight:800;color:#f8fafc;letter-spacing:.8px;">POLARITY</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="pl-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="pl-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="pol-body">' +
        '<div class="pol-scope"><canvas id="pl-cv"></canvas></div>' +
        '<div class="pol-btns">' +
          '<button class="pol-b" id="pl-L" type="button">Ø LEFT 180°</button>' +
          '<button class="pol-b" id="pl-R" type="button">Ø RIGHT 180°</button>' +
          '<button class="pol-b" id="pl-LR" type="button">Ø BOTH 180°</button>' +
          '<button class="pol-b cyn" id="pl-OFF" type="button">NORMAL 0°</button>' +
        '</div>' +
      '</div>';
    document.body.appendChild(ePL);
    mkWinDrag(ePL, document.getElementById('pl-drg'));

    var setPolM = function(m){ liveCfg.polarity.on = (m !== 'off'); liveCfg.polarity.mode = m; commitLive(); };
    document.getElementById('pl-L').onclick = function(){ setPolM(liveCfg.polarity.mode === 'L' ? 'off' : 'L'); };
    document.getElementById('pl-R').onclick = function(){ setPolM(liveCfg.polarity.mode === 'R' ? 'off' : 'R'); };
    document.getElementById('pl-LR').onclick = function(){ setPolM(liveCfg.polarity.mode === 'LR' ? 'off' : 'LR'); };
    document.getElementById('pl-OFF').onclick = function(){ setPolM('off'); };
    document.getElementById('pl-pwr').onclick = function(){ liveCfg.polarity.on = !liveCfg.polarity.on; commitLive(); };
    document.getElementById('pl-cls').onclick = function(){ closePluginWindow('polarity'); };

    function drawPL(){
      var cv = document.getElementById('pl-cv'); if(!cv) return;
      var w = 298, h = 78;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#090c11'; g.fillRect(0, 0, w, h);
      g.strokeStyle = 'rgba(255,255,255,0.08)'; g.lineWidth = 1;
      g.beginPath(); g.moveTo(0, h/2); g.lineTo(w, h/2); g.stroke();

      var pl = liveCfg.polarity;
      var invL = pl.on && (pl.mode === 'L' || pl.mode === 'LR');
      var invR = pl.on && (pl.mode === 'R' || pl.mode === 'LR');
      var drawWave = function(col, inv, yOff){
        g.strokeStyle = col; g.lineWidth = 2.0; g.beginPath();
        for(var x = 8; x < w - 8; x += 2){
          var ph = ((x - 8) / (w - 16)) * Math.PI * 4;
          var y = h/2 + yOff + Math.sin(ph) * (inv ? 22 : -22);
          if(x === 8) g.moveTo(x, y); else g.lineTo(x, y);
        }
        g.stroke();
      };
      drawWave('#38bdf8', invL, -1.5);
      drawWave('#fb7185', invR, 1.5);

      var corr = (invL === invR) ? '+1.0 IN-PHASE' : '-1.0 OUT-OF-PHASE';
      g.fillStyle = (invL === invR) ? '#4ade80' : '#fb7185';
      g.font = 'bold 8.5px monospace'; g.textAlign = 'right';
      g.fillText(corr, w - 8, 12);
      g.textAlign = 'left'; g.fillStyle = '#38bdf8'; g.fillText('L ' + (invL ? '180°' : '0°'), 8, 12);
      g.fillStyle = '#fb7185'; g.fillText('R ' + (invR ? '180°' : '0°'), 52, 12);
    }

    // =========================================================================
    // 8. BlueLab BL-Precedence (#vst-precedence) — Authentic BlueLab Spatial UI
    // =========================================================================
    var ePR = document.createElement('div'); ePR.id = 'vst-precedence'; ePR.className = 'lvst';
    ePR.innerHTML =
      '<div class="lvst-hdr" id="pr-drg">' +
        '<div class="lvst-hdr-l"><span style="font-size:9px;font-weight:900;color:#38bdf8;letter-spacing:1.3px;">BLUELAB</span><span style="font-size:11.5px;font-weight:700;color:#e0f2fe;">PRECEDENCE</span></div>' +
        '<div class="lvst-hdr-r">' +
          '<button class="lvst-pwr" id="pr-pwr" type="button"><i></i><span>ON</span></button>' +
          '<button class="lvst-cls" id="pr-cls" type="button">×</button>' +
        '</div>' +
      '</div>' +
      '<div class="pr-body">' +
        '<div class="pr-stage"><canvas id="pr-cv"></canvas></div>' +
        '<div class="sk-row" id="pr-knobs"></div>' +
      '</div>';
    document.body.appendChild(ePR);
    mkWinDrag(ePR, document.getElementById('pr-drg'));

    var prKnobBox = document.getElementById('pr-knobs');
    prKnobBox.appendChild(createKnob({ id:'pr-del', label:'Precedence', size:'lg', min:-100, max:100, def:0, step:1, bipolar:true, accent:'#38bdf8', fmt:function(v){return (v>=0?'+':'')+(v*0.05).toFixed(2)+' ms';}, get:function(){return Math.round((liveCfg.precedence.delay||0)*100);}, set:function(v){liveCfg.precedence.on=true;liveCfg.precedence.delay=v/100;} }));

    document.getElementById('pr-pwr').onclick = function(){ liveCfg.precedence.on = !liveCfg.precedence.on; commitLive(); };
    document.getElementById('pr-cls').onclick = function(){ closePluginWindow('precedence'); };

    function drawPR(){
      var cv = document.getElementById('pr-cv'); if(!cv) return;
      var w = 318, h = 126, cx = w/2, cy = h - 18, rad = 92;
      var g = prepCanvas(cv, w, h);
      g.fillStyle = '#060c16'; g.fillRect(0, 0, w, h);
      g.strokeStyle = 'rgba(56,189,248,0.18)'; g.lineWidth = 1;
      [0.35, 0.65, 0.95].forEach(function(k){ g.beginPath(); g.arc(cx, cy, rad*k, Math.PI, 0); g.stroke(); });
      g.beginPath(); g.moveTo(cx, cy); g.lineTo(cx, cy - rad - 4); g.stroke();

      var prD = Math.max(-1, Math.min(1, Number(liveCfg.precedence.delay) || 0));
      var ang = -Math.PI/2 + prD * (Math.PI * 0.46);
      var ox = cx + Math.cos(ang) * (rad * 0.78), oy = cy + Math.sin(ang) * (rad * 0.78);

      // Beam from listener to precedence spot
      var bg = g.createLinearGradient(cx, cy, ox, oy);
      bg.addColorStop(0, 'rgba(56,189,248,0.1)'); bg.addColorStop(1, 'rgba(56,189,248,0.55)');
      g.strokeStyle = bg; g.lineWidth = 3;
      g.beginPath(); g.moveTo(cx, cy); g.lineTo(ox, oy); g.stroke();

      g.save(); g.shadowColor = '#38bdf8'; g.shadowBlur = 14;
      g.fillStyle = '#38bdf8'; g.beginPath(); g.arc(ox, oy, 8, 0, Math.PI*2); g.fill(); g.restore();
      g.strokeStyle = '#e0f2fe'; g.lineWidth = 1.6; g.stroke();

      g.fillStyle = '#38bdf8'; g.beginPath(); g.arc(cx, cy, 7, 0, Math.PI*2); g.fill();
      g.fillStyle = '#7dd3fc'; g.font = 'bold 8.5px monospace'; g.textAlign = 'left'; g.fillText('-5.0 ms L', 8, h - 6);
      g.textAlign = 'right'; g.fillText('+5.0 ms R', w - 8, h - 6);
    }

    var prCv = document.getElementById('pr-cv'), prDrag = false;
    function prPick(e){
      var r = prCv.getBoundingClientRect();
      var cx = r.left + r.width/2, cy = r.top + r.height - 18;
      var ang = Math.atan2(Math.min(-4, e.clientY - cy), e.clientX - cx);
      var norm = Math.max(-1, Math.min(1, (ang + Math.PI/2) / (Math.PI * 0.46)));
      liveCfg.precedence.on = true;
      liveCfg.precedence.delay = Math.round(norm * 100) / 100;
      commitLive();
    }
    prCv.addEventListener('pointerdown', function(e){ prDrag = true; try{prCv.setPointerCapture(e.pointerId);}catch(_){} prPick(e); e.preventDefault(); });
    prCv.addEventListener('pointermove', function(e){ if(prDrag) prPick(e); });
    prCv.addEventListener('pointerup', function(){ prDrag = false; });

    // =========================================================================
    // Plugin Registry & Window Orchestration
    // =========================================================================
    var PLUGINS = [
      { key:'stereoEnc',   winId:'vst-stereoenc',   name:'IEM StereoEncoder',      chkId:'chk_plg_stereoEnc' },
      { key:'vumt',        winId:'vst-vumt',        name:'Klanghelm VUMT deluxe',  chkId:'chk_plg_vumt' },
      { key:'effector',    winId:'vst-effector',    name:'Image-Line Effector',    chkId:'chk_plg_effector' },
      { key:'quickHaas',   winId:'vst-quickhaas',   name:'Venn Audio QuickHaas',   chkId:'chk_plg_quickHaas' },
      { key:'psypan',      winId:'vst-psypan',      name:'GFM Psypan',             chkId:'chk_plg_psypan' },
      { key:'panipulator', winId:'vst-panipulator', name:'Boz Panipulator 3',      chkId:'chk_plg_panipulator' },
      { key:'polarity',    winId:'vst-polarity',    name:'Polarity',               chkId:'chk_plg_polarity' },
      { key:'precedence',  winId:'vst-precedence',  name:'BlueLab BL-Precedence',  chkId:'chk_plg_precedence' },
      { key:'wider',       winId:'pv-wider',        name:'Polyverse Wider',        chkId:'chk_plg_wider' }
    ];

    function openPluginWindow(key, autoEnable){
      var pl = PLUGINS.find(function(x){ return x.key === key; });
      if(!pl) return;
      var w = document.getElementById(pl.winId);
      if(!w) return;
      if(autoEnable && key !== 'wider' && liveCfg[key]){ liveCfg[key].on = true; }
      w.classList.add('on');
      bringFront(w);
      clampWinIntoView(w);
      syncAllPluginUIs();
      syncPluginTabSwitches();
      if(autoEnable && key !== 'wider') commitLive(true);
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    }

    function closePluginWindow(key, alsoDisable){
      var pl = PLUGINS.find(function(x){ return x.key === key; });
      if(!pl) return;
      var w = document.getElementById(pl.winId);
      if(w) w.classList.remove('on');
      if(alsoDisable && key !== 'wider' && liveCfg[key]){
        liveCfg[key].on = false;
        commitLive(true);
      }
      syncPluginTabSwitches();
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    }

    function syncPluginTabSwitches(){
      PLUGINS.forEach(function(pl){
        var chk = document.getElementById(pl.chkId);
        var w = document.getElementById(pl.winId);
        if(chk && w){ chk.checked = w.classList.contains('on'); }
      });
    }

    function syncAllPluginUIs(){
      var setPwr = function(id, on){
        var el = document.getElementById(id);
        if(!el) return;
        el.classList.toggle('on', !!on);
        var sp = el.querySelector('span'); if(sp) sp.textContent = on ? 'ON' : 'OFF';
      };
      setPwr('se-pwr', liveCfg.stereoEnc.on);
      var sn = document.getElementById('se-sn3d');
      if(sn){ sn.textContent = (liveCfg.stereoEnc.sn3d === false) ? 'N3D' : 'SN3D'; sn.classList.toggle('on', liveCfg.stereoEnc.sn3d !== false); }

      setPwr('vu-pwr', liveCfg.vumt.on);
      document.getElementById('vu-polL').classList.toggle('on', !!liveCfg.vumt.polL);
      document.getElementById('vu-polR').classList.toggle('on', !!liveCfg.vumt.polR);
      document.getElementById('vu-lnk').classList.toggle('on', !!liveCfg.vumt.link);
      var vm = liveCfg.vumt.monitor || 'stereo';
      document.getElementById('vu-swp').classList.toggle('on', vm === 'swap');
      document.getElementById('vu-mono').classList.toggle('on', vm === 'mono' || vm === 'mid');
      document.getElementById('vu-side').classList.toggle('on', vm === 'side');
      document.getElementById('vu-sl').classList.toggle('on', vm === 'left');
      document.getElementById('vu-sr').classList.toggle('on', vm === 'right');

      setPwr('ef-pwr', liveCfg.effector.on);
      var efByp = document.getElementById('ef-byp');
      if(efByp){ efByp.classList.toggle('on', !!liveCfg.effector.bypass); efByp.textContent = liveCfg.effector.bypass ? 'BYPASSED' : 'BYPASS'; }
      var efM = (liveCfg.effector.mode !== undefined) ? Number(liveCfg.effector.mode) : 7;
      eEF.querySelectorAll('.ef-pad').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-m')) === efM); });

      setPwr('qh-pwr', liveCfg.quickHaas.on);
      var qSt = Number(liveCfg.quickHaas.stereoType) || 0;
      eQH.querySelectorAll('.qh-m').forEach(function(b){ b.classList.toggle('on', Number(b.getAttribute('data-st')) === qSt); });

      setPwr('pp-pwr', liveCfg.psypan.on);

      setPwr('pn-pwr', liveCfg.panipulator.on);
      var pm = liveCfg.panipulator.mode || (liveCfg.panipulator.mono ? 'mono' : 'stereo');
      document.getElementById('pn-mono').classList.toggle('on', pm === 'mono');
      document.getElementById('pn-left').classList.toggle('on', pm === 'left');
      document.getElementById('pn-right').classList.toggle('on', pm === 'right');
      document.getElementById('pn-diff').classList.toggle('on', pm === 'diff');
      document.getElementById('pn-st').classList.toggle('on', pm === 'stereo' && !liveCfg.panipulator.swap && !liveCfg.panipulator.polL && !liveCfg.panipulator.polR);
      document.getElementById('pn-swap').classList.toggle('on', !!liveCfg.panipulator.swap);
      document.getElementById('pn-pl').classList.toggle('on', !!liveCfg.panipulator.polL);
      document.getElementById('pn-pr').classList.toggle('on', !!liveCfg.panipulator.polR);

      setPwr('pl-pwr', liveCfg.polarity.on);
      var polM = liveCfg.polarity.mode || 'off';
      document.getElementById('pl-L').classList.toggle('on', liveCfg.polarity.on && polM === 'L');
      document.getElementById('pl-R').classList.toggle('on', liveCfg.polarity.on && polM === 'R');
      document.getElementById('pl-LR').classList.toggle('on', liveCfg.polarity.on && polM === 'LR');
      document.getElementById('pl-OFF').classList.toggle('on', !liveCfg.polarity.on || polM === 'off');

      setPwr('pr-pwr', liveCfg.precedence.on);

      refreshAllKnobs();
      drawSE(); drawVUMeters(-22, 0); drawEF(); drawQH(); drawPP(); drawPL(); drawPR();
    }

    // =========================================================================
    // Real-Time Advanced Spot Editor (#vst-spot-editor) — Opened on Double-Tap
    // =========================================================================
    var eEd = document.createElement('div'); eEd.id = 'vst-spot-editor'; eEd.className = 'lvst';
    eEd.innerHTML =
      '<div class="lvst-hdr" id="ed-drg">' +
        '<div class="lvst-hdr-l"><span id="ed-title" style="font-size:11.5px;font-weight:800;color:#fff;">Editor de Paneo</span><span class="ed-badge">EN VIVO</span></div>' +
        '<div class="lvst-hdr-r"><button class="lvst-cls" id="ed-cls" type="button">×</button></div>' +
      '</div>' +
      '<div class="se-body" id="ed-body"></div>';
    document.body.appendChild(eEd);
    mkWinDrag(eEd, document.getElementById('ed-drg'));
    document.getElementById('ed-cls').onclick = function(){ eEd.classList.remove('on'); if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25); };

    function updateSpotEditorValues(){
      // Refresh knob visuals inside editor without losing scroll position
      refreshAllKnobs();
    }

    function openSpotEditor(spotId){
      var list = window.__LANDER_PAN_PRESETS || [];
      var sp = list.find(function(x){ return x.id === spotId; });
      if(!sp) return;
      if(currentSpotId !== spotId){ selectPanPreset(spotId); }
      document.getElementById('ed-title').textContent = sp.name;
      var body = document.getElementById('ed-body');
      body.innerHTML = '';

      var addPluginCard = function(key, title, buildControls){
        var isOn = !!(liveCfg[key] && liveCfg[key].on);
        var card = document.createElement('div');
        card.className = 'ed-card' + (isOn ? ' act' : '');
        var h = document.createElement('div'); h.className = 'ed-card-h';
        var t = document.createElement('div'); t.className = 'ed-card-t'; t.textContent = title;
        var btns = document.createElement('div'); btns.style.cssText = 'display:flex;gap:4px;';
        var bOn = document.createElement('button'); bOn.type = 'button'; bOn.className = 'ed-mini-btn' + (isOn ? ' on' : ''); bOn.textContent = isOn ? 'ON' : 'OFF';
        bOn.onclick = function(){
          liveCfg[key].on = !liveCfg[key].on;
          commitLive(true);
          openSpotEditor(spotId);
        };
        var bGui = document.createElement('button'); bGui.type = 'button'; bGui.className = 'ed-mini-btn'; bGui.textContent = 'Abrir VST';
        bGui.onclick = function(){ openPluginWindow(key, false); };
        btns.appendChild(bOn); btns.appendChild(bGui);
        h.appendChild(t); h.appendChild(btns);
        card.appendChild(h);
        if(isOn && buildControls){
          var row = document.createElement('div'); row.className = 'sk-row'; row.style.marginTop = '6px';
          buildControls(row);
          card.appendChild(row);
        }
        body.appendChild(card);
      };

      addPluginCard('stereoEnc', 'IEM StereoEncoder', function(r){
        r.appendChild(createKnob({ id:'ed-se-az', label:'Azimuth', size:'sm', min:-180, max:180, def:0, step:0.5, bipolar:true, accent:'#f59e0b', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.az||0;}, set:function(v){liveCfg.stereoEnc.az=v;} }));
        r.appendChild(createKnob({ id:'ed-se-el', label:'Elev', size:'sm', min:-90, max:90, def:0, step:0.5, bipolar:true, accent:'#38bdf8', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.el||0;}, set:function(v){liveCfg.stereoEnc.el=v;} }));
        r.appendChild(createKnob({ id:'ed-se-rl', label:'Roll', size:'sm', min:-180, max:180, def:0, step:0.5, bipolar:true, accent:'#c084fc', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.roll||0;}, set:function(v){liveCfg.stereoEnc.roll=v;} }));
        r.appendChild(createKnob({ id:'ed-se-wd', label:'Width', size:'sm', min:-360, max:360, def:0, step:0.5, bipolar:true, accent:'#2dd4bf', fmt:function(v){return v.toFixed(1)+'°';}, get:function(){return liveCfg.stereoEnc.width||0;}, set:function(v){liveCfg.stereoEnc.width=v;} }));
      });
      addPluginCard('vumt', 'Klanghelm VUMT deluxe', function(r){
        r.appendChild(createKnob({ id:'ed-vu-l', label:'Trim L', size:'sm', min:-24, max:24, def:0, step:0.2, bipolar:true, accent:'#f59e0b', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+'dB';}, get:function(){return liveCfg.vumt.trimL||0;}, set:function(v){liveCfg.vumt.trimL=v;} }));
        r.appendChild(createKnob({ id:'ed-vu-r', label:'Trim R', size:'sm', min:-24, max:24, def:0, step:0.2, bipolar:true, accent:'#f59e0b', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+'dB';}, get:function(){return liveCfg.vumt.trimR||0;}, set:function(v){liveCfg.vumt.trimR=v;} }));
        r.appendChild(createKnob({ id:'ed-vu-m', label:'Mid', size:'sm', min:-24, max:24, def:0, step:0.2, bipolar:true, accent:'#e5d7b8', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+'dB';}, get:function(){return liveCfg.vumt.trimMid||0;}, set:function(v){liveCfg.vumt.trimMid=v;} }));
        r.appendChild(createKnob({ id:'ed-vu-s', label:'Side', size:'sm', min:-24, max:24, def:0, step:0.2, bipolar:true, accent:'#e5d7b8', fmt:function(v){return (v>=0?'+':'')+v.toFixed(1)+'dB';}, get:function(){return liveCfg.vumt.trimSide||0;}, set:function(v){liveCfg.vumt.trimSide=v;} }));
      });
      addPluginCard('quickHaas', 'Venn Audio QuickHaas', function(r){
        r.appendChild(createKnob({ id:'ed-qh-ms', label:'Delay ms', size:'sm', min:-20, max:20, def:0, step:0.1, bipolar:true, accent:'#2dd4bf', fmt:function(v){return v.toFixed(1)+'ms';}, get:function(){return liveCfg.quickHaas.ms||0;}, set:function(v){liveCfg.quickHaas.ms=v;} }));
      });
      addPluginCard('psypan', 'GFM Psypan', function(r){
        r.appendChild(createKnob({ id:'ed-pp-p', label:'Pan', size:'sm', min:0, max:100, def:50, step:1, accent:'#60a5fa', fmt:function(v){return Math.round(v)+'%';}, get:function(){return (liveCfg.psypan.pan!==undefined?liveCfg.psypan.pan:0.5)*100;}, set:function(v){liveCfg.psypan.pan=v/100;} }));
        r.appendChild(createKnob({ id:'ed-pp-w', label:'Width', size:'sm', min:0, max:100, def:50, step:1, accent:'#38bdf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return (liveCfg.psypan.width!==undefined?liveCfg.psypan.width:0.5)*100;}, set:function(v){liveCfg.psypan.width=v/100;} }));
        r.appendChild(createKnob({ id:'ed-pp-i', label:'X-ITD', size:'sm', min:0, max:100, def:50, step:1, accent:'#818cf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return (liveCfg.psypan.xitd!==undefined?liveCfg.psypan.xitd:0.5)*100;}, set:function(v){liveCfg.psypan.xitd=v/100;} }));
      });
      addPluginCard('effector', 'Image-Line Effector', function(r){
        r.appendChild(createKnob({ id:'ed-ef-x', label:'Pad X', size:'sm', min:0, max:100, def:50, step:1, accent:'#38bdf8', fmt:function(v){return (v/100).toFixed(2);}, get:function(){return (liveCfg.effector.x!==undefined?liveCfg.effector.x:0.5)*100;}, set:function(v){liveCfg.effector.bypass=false;liveCfg.effector.x=v/100;} }));
        r.appendChild(createKnob({ id:'ed-ef-y', label:'Pad Y', size:'sm', min:0, max:100, def:50, step:1, accent:'#38bdf8', fmt:function(v){return (v/100).toFixed(2);}, get:function(){return (liveCfg.effector.y!==undefined?liveCfg.effector.y:0.5)*100;}, set:function(v){liveCfg.effector.bypass=false;liveCfg.effector.y=v/100;} }));
      });
      addPluginCard('precedence', 'BlueLab BL-Precedence', function(r){
        r.appendChild(createKnob({ id:'ed-pr-d', label:'Delay', size:'sm', min:-100, max:100, def:0, step:1, bipolar:true, accent:'#38bdf8', fmt:function(v){return (v*0.05).toFixed(2)+'ms';}, get:function(){return Math.round((liveCfg.precedence.delay||0)*100);}, set:function(v){liveCfg.precedence.delay=v/100;} }));
      });
      addPluginCard('panipulator', 'Boz Panipulator 3', function(r){
        r.appendChild(createKnob({ id:'ed-pn-g', label:'Trim', size:'sm', min:-24, max:12, def:0, step:0.5, bipolar:true, accent:'#f59e0b', fmt:function(v){return v.toFixed(1)+'dB';}, get:function(){return liveCfg.panipulator.outGainDb||0;}, set:function(v){liveCfg.panipulator.outGainDb=v;} }));
        r.appendChild(createKnob({ id:'ed-pn-m', label:'Mix', size:'sm', min:0, max:100, def:100, step:1, accent:'#38bdf8', fmt:function(v){return Math.round(v)+'%';}, get:function(){return liveCfg.panipulator.mix!==undefined?liveCfg.panipulator.mix:100;}, set:function(v){liveCfg.panipulator.mix=v;} }));
      });
      addPluginCard('polarity', 'Polarity', null);

      var acts = document.createElement('div'); acts.className = 'ed-acts';
      var bSave = document.createElement('button'); bSave.type = 'button'; bSave.className = 'ed-act pri'; bSave.textContent = 'Guardar Spot';
      bSave.onclick = function(){
        saveCustomSpot(spotId, liveCfg);
        bSave.textContent = '✓ Guardado';
        setTimeout(function(){ bSave.textContent = 'Guardar Spot'; }, 1100);
      };
      var bRes = document.createElement('button'); bRes.type = 'button'; bRes.className = 'ed-act'; bRes.textContent = 'Restaurar Original';
      bRes.onclick = function(){
        resetCustomSpot(spotId);
        selectPanPreset(spotId);
        openSpotEditor(spotId);
      };
      acts.appendChild(bSave); acts.appendChild(bRes);
      body.appendChild(acts);

      eEd.classList.add('on');
      bringFront(eEd);
      clampWinIntoView(eEd);
      if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
    }

    // =========================================================================
    // Select Panning Preset (called by Paneos tab switch or programmatically)
    // =========================================================================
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
      commitLive(true);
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
    };

    // =========================================================================
    // Inject Native "Paneos" & "Plugins" Sidebar Tabs Inside #yex-root
    // (100% identical to existing Hook .ym-side / .ym-tab / .ym-grp / .yx-chk-row)
    // =========================================================================
    function injectNativeHookTabs(){
      var root = document.getElementById('yex-root');
      if(!root) return false;
      var scroll = root.querySelector('.yx-scroll');
      var navHost = root.querySelector('.ym-side') || root.querySelector('.ym-tabs');
      if(!scroll || !navHost) return false;
      if(document.getElementById('ym-tab-paneos')) return true;

      var mkSvg = function(paths){
        return '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">' + paths + '</svg>';
      };

      // --- TAB 1: PANEOS ---
      var paneosPane = document.createElement('div');
      paneosPane.className = 'ym-pane';
      paneosPane.id = 'ym-pane-paneos';
      var hint = document.createElement('div');
      hint.className = 'lp-hint';
      hint.textContent = '1 toque: activar · 2 toques: editar en tiempo real';
      paneosPane.appendChild(hint);

      var addGrp = function(parent, title){
        var d = document.createElement('div');
        d.className = 'ym-grp';
        d.textContent = title;
        parent.appendChild(d);
      };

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
          var row = document.createElement('div');
          row.className = 'yx-chk-row lp-pan-row';
          row.setAttribute('data-pan-row', sp.id);
          var inp = document.createElement('input');
          inp.type = 'checkbox';
          inp.id = 'chk_pan_' + sp.id;
          inp.setAttribute('data-pan-id', sp.id);
          inp.checked = (currentSpotId === sp.id);
          var lbl = document.createElement('label');
          lbl.setAttribute('for', inp.id);
          lbl.textContent = sp.name;
          row.appendChild(inp);
          row.appendChild(lbl);

          inp.addEventListener('change', function(){
            if(inp.checked){ selectPanPreset(sp.id); }
            else if(currentSpotId === sp.id){ selectPanPreset('off'); }
          });

          // Double-tap anywhere on the row (works on iOS touch & desktop!) -> Real-Time Spot Editor
          var lastTapAt = 0;
          row.addEventListener('pointerup', function(e){
            if(e.target === inp) return;
            var now = Date.now();
            if(now - lastTapAt < 380){
              lastTapAt = 0;
              e.preventDefault();
              openSpotEditor(sp.id);
            }else{
              lastTapAt = now;
            }
          });
          row.addEventListener('dblclick', function(e){
            e.preventDefault();
            openSpotEditor(sp.id);
          });

          paneosPane.appendChild(row);
        });
      });

      // --- TAB 2: PLUGINS ---
      var pluginsPane = document.createElement('div');
      pluginsPane.className = 'ym-pane';
      pluginsPane.id = 'ym-pane-plugins';
      addGrp(pluginsPane, 'Plugins VST (PC)');
      PLUGINS.forEach(function(pl){
        var row = document.createElement('div');
        row.className = 'yx-chk-row';
        var inp = document.createElement('input');
        inp.type = 'checkbox';
        inp.id = pl.chkId;
        var lbl = document.createElement('label');
        lbl.setAttribute('for', pl.chkId);
        lbl.textContent = pl.name;
        row.appendChild(inp);
        row.appendChild(lbl);

        inp.addEventListener('change', function(){
          if(inp.checked){ openPluginWindow(pl.key, true); }
          else { closePluginWindow(pl.key, true); }
        });
        pluginsPane.appendChild(row);
      });

      scroll.appendChild(paneosPane);
      scroll.appendChild(pluginsPane);

      // Build sidebar tab buttons matching exact .ym-tab style
      var tabPaneos = document.createElement('button');
      tabPaneos.type = 'button'; tabPaneos.className = 'ym-tab'; tabPaneos.id = 'ym-tab-paneos';
      tabPaneos.innerHTML = mkSvg('<circle cx="12" cy="12" r="9"/><path d="M12 3v4M12 17v4M3 12h4M17 12h4"/><circle cx="12" cy="12" r="2.5"/>') + '<span>Paneos</span>';

      var tabPlugins = document.createElement('button');
      tabPlugins.type = 'button'; tabPlugins.className = 'ym-tab'; tabPlugins.id = 'ym-tab-plugins';
      tabPlugins.innerHTML = mkSvg('<rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="12" r="2.2"/><circle cx="15" cy="12" r="2.2"/><line x1="9" y1="8" x2="9" y2="9.8"/><line x1="15" y1="8" x2="15" y2="9.8"/>') + '<span>Plugins</span>';

      var activateCustomTab = function(tabEl, paneEl){
        navHost.querySelectorAll('.ym-tab').forEach(function(b){ b.classList.remove('on'); });
        scroll.querySelectorAll('.ym-pane').forEach(function(p){ p.classList.remove('on'); });
        tabEl.classList.add('on');
        paneEl.classList.add('on');
        scroll.scrollTop = 0;
        if(window.__landerReportStealthRects) setTimeout(window.__landerReportStealthRects, 25);
      };

      // Ensure clicking ANY existing tab cleanly deactivates Paneos & Plugins
      navHost.querySelectorAll('.ym-tab').forEach(function(tb){
        tb.addEventListener('click', function(){
          tabPaneos.classList.remove('on'); paneosPane.classList.remove('on');
          tabPlugins.classList.remove('on'); pluginsPane.classList.remove('on');
        });
      });
      tabPaneos.addEventListener('click', function(){ activateCustomTab(tabPaneos, paneosPane); });
      tabPlugins.addEventListener('click', function(){ activateCustomTab(tabPlugins, pluginsPane); });

      // Insert Paneos & Plugins right after Stereo tab (index 2) so they're front-and-center!
      var existingTabs = navHost.querySelectorAll('.ym-tab');
      if(existingTabs.length >= 2 && existingTabs[2]){
        navHost.insertBefore(tabPaneos, existingTabs[2]);
        navHost.insertBefore(tabPlugins, existingTabs[2]);
      }else{
        navHost.appendChild(tabPaneos);
        navHost.appendChild(tabPlugins);
      }

      // Hook search bar (#ym-q) cleanly so searching also filters Paneos & Plugins
      var qIn = root.querySelector('#ym-q');
      if(qIn){
        qIn.addEventListener('input', function(){
          var q = (qIn.value || '').trim();
          if(q){
            paneosPane.classList.remove('on');
            pluginsPane.classList.remove('on');
          }else{
            if(tabPaneos.classList.contains('on')) activateCustomTab(tabPaneos, paneosPane);
            else if(tabPlugins.classList.contains('on')) activateCustomTab(tabPlugins, pluginsPane);
          }
        });
      }

      // Sync Wider close button with Plugins tab switch
      var wCls = document.getElementById('w-cls');
      if(wCls){ wCls.addEventListener('click', function(){ setTimeout(syncPluginTabSwitches, 15); }); }

      return true;
    }

    if(!injectNativeHookTabs()){
      setTimeout(injectNativeHookTabs, 120);
      setTimeout(injectNativeHookTabs, 450);
    }

    syncAllPluginUIs();
    syncPluginTabSwitches();
  }catch(e){
    try{ console.warn('[Lander PanVST v10.25]', e); }catch(_){}
  }
})();
  }catch(_){}
})();
})();
