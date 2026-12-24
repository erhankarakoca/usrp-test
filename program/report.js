document.querySelectorAll('svg.chart').forEach(function(svg){
  var d=JSON.parse(svg.dataset.points),fig=svg.closest('figure'),tip=fig.querySelector('.tip'),cross=svg.querySelector('.cross'),n=d.y[0].length,at=n>>1;
  function row(cls,value,name){var p=document.createElement('div'),i=document.createElement('i'),b=document.createElement('b');if(cls)i.className=cls;b.textContent=value;p.append(i,b,document.createTextNode(' '+name));return p}
  function show(k){at=Math.max(0,Math.min(n-1,k));var x=d.px?d.px[at]:d.left+at/(n-1)*d.width;cross.setAttribute('x1',x);cross.setAttribute('x2',x);cross.style.visibility=tip.style.visibility='visible';
    tip.textContent='';var h=document.createElement('div');h.textContent=d.labels?d.labels[at]:(d.x0+at*(d.x1-d.x0)/(n-1)).toFixed(d.digits)+' '+d.unit;tip.append(h);
    d.y.forEach(function(y,i){tip.append(row(i?'o':'',y[at]+' '+(d.yunit||'dBFS'),d.names[i]))});
    var r=svg.getBoundingClientRect(),f=fig.getBoundingClientRect(),px=x*r.width/d.total;tip.style.top=(r.top-f.top+8)+'px';
    tip.style.left=Math.max(0,px+tip.offsetWidth+14>f.width?px-tip.offsetWidth-12:px+12)+'px'}
  function hide(){cross.style.visibility=tip.style.visibility='hidden'}
  svg.addEventListener('pointermove',function(e){var r=svg.getBoundingClientRect();
    if(d.px){var p=(e.clientX-r.left)*d.total/r.width,near=0;d.px.forEach(function(v,j){if(Math.abs(v-p)<Math.abs(d.px[near]-p))near=j});show(near);return}
    var k=Math.round(((e.clientX-r.left)*d.total/r.width-d.left)/d.width*(n-1)),best=Math.max(0,Math.min(n-1,k));
    for(var j=Math.max(0,k-6);j<=Math.min(n-1,k+6);j++)if(d.y[0][j]>d.y[0][best]+6)best=j; // snap to a nearby peak
    show(best)});
  svg.addEventListener('pointerleave',hide);svg.addEventListener('focus',function(){show(at)});svg.addEventListener('blur',hide);
  svg.addEventListener('keydown',function(e){var q=d.px?1:4,s={ArrowLeft:-q,ArrowRight:q}[e.key];if(s){show(at+s);e.preventDefault()}});
});
window.addEventListener('beforeprint',function(){document.querySelectorAll('details').forEach(function(x){x.open=true})});
