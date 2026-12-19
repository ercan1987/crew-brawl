#include <math.h>
/* Zero-delay-feedback state-variable filter (Cytomic/Simper), per-sample cutoff. mode 0=LP 1=BP 2=HP */
void svf(const float* x, const float* fc, int n, float q, float sr, int mode, float* out){
  float ic1=0, ic2=0; float k = 2.0f - 2.0f*q; if(k<0.05f) k=0.05f;
  for(int i=0;i<n;i++){
    float f = fc[i]; if(f<20.f) f=20.f; if(f>sr*0.45f) f=sr*0.45f;
    float g = tanf((float)M_PI*f/sr);
    float a1 = 1.0f/(1.0f+g*(g+k)), a2=g*a1, a3=g*a2;
    float v3 = x[i]-ic2, v1 = a1*ic1 + a2*v3, v2 = ic2 + a2*ic1 + a3*v3;
    ic1 = 2*v1-ic1; ic2 = 2*v2-ic2;
    out[i] = mode==0? v2 : (mode==1? v1 : x[i]-k*v1-v2);
  }
}
static inline float blep(float t, float dt){
  if(t<dt){ t/=dt; return t+t-t*t-1.0f; }
  if(t>1.0f-dt){ t=(t-1.0f)/dt; return t*t+t+t+1.0f; }
  return 0.f;
}
/* bandbegrenzter Saw/Square/Pulse mit per-sample Frequenz; shape 0 saw, 1 pulse(pw) */
void osc(const float* freq, int n, float sr, float phase, int shape, float pw, float* out){
  float p=phase;
  for(int i=0;i<n;i++){
    float dt = freq[i]/sr; if(dt>0.49f) dt=0.49f;
    float v;
    if(shape==0){ v = 2.0f*p-1.0f; v -= blep(p,dt); }
    else { v = p<pw?1.0f:-1.0f; v += blep(p,dt); float q=p-pw; if(q<0)q+=1.0f; v -= blep(q,dt); }
    out[i]=v; p+=dt; if(p>=1.0f) p-=1.0f;
  }
}
