(function(){
  var words={PASS:['\u2713','Pass'],FAIL:['\u2715','Fail'],WARN:['!','Check'],SKIP:['?','Not tested'],INCOMPLETE:['?','Incomplete'],TESTING:['','Testing'],'N/A':['','n/a'],INFO:['i','Info']};
  var state=null,shown='',$=function(id){return document.getElementById(id)};
  function el(tag,cls,text){var e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;return e}
  function list(x){return x===undefined||x===null||x===''?[]:[].concat(x)}
  function chip(s){var w=words[s];if(!w)return el('span','open','\u2013');var c=el('span','chip '+s.replace('/',''));
    if(s!=='N/A'){var i=el('span','icon'+(s==='TESTING'?' busy':''),w[0]);i.setAttribute('aria-hidden','true');c.append(i)}c.append(w[1]);return c}
  function unit(r){
    var c=el('article','card unit'+(r.here?'':' away')),h=el('header');h.append(el('h3','',r.model),chip(r.verdict));
    var t=el('ul');list(r.tests).forEach(function(q){var l=el('li');l.append(el('span','',q.name),q.name==='Transmit'&&q.status==='N/A'?el('span','open','receive-only'):chip(q.status));t.append(l)});
    c.append(h,el('div','label','Serial number'),el('div','sn',r.serial),el('div','meta',(r.here?r.where:'not connected now')+(r.speed?' \u00b7 '+r.speed:'')),t);
    list(r.notes).slice(0,4).forEach(function(n){c.append(el('p','note'+(r.verdict==='FAIL'?'':' soft'),n))});return c}
  function draw(d){
    $('virtual').hidden=!d.virtual;$('headline').textContent=d.headline;$('detail').textContent=d.detail;$('now').className='card now '+d.phase;
    $('report').hidden=!d.report;if(d.report)$('report').href='../'+encodeURIComponent(d.report);
    $('steps').hidden=$('long').hidden=d.phase==='wait'||d.phase==='done'||d.phase==='stopped';
    Array.prototype.forEach.call($('steps').children,function(li,i){li.className=i+1<d.step?'past':i+1===d.step?'now-step':''});
    $('radios').replaceChildren.apply($('radios'),list(d.radios).map(unit));
    $('log').hidden=!list(d.latest).length;$('latest').replaceChildren.apply($('latest'),list(d.latest).slice().reverse().map(function(x){return el('li','',x)}));
    $('hints').hidden=!list(d.hints).length;$('hintlist').replaceChildren.apply($('hintlist'),list(d.hints).map(function(x){return el('li','',x)}));
    document.title=d.headline+' \u2013 USRP test'}
  window.update=function(d){state=d;var key=JSON.stringify(Object.assign({},d,{time:0}));if(key!==shown){shown=key;draw(d)}};
  function silent(){ // the program writes at least every few seconds while it runs
    if(!state||state.phase==='done'||state.phase==='stopped')return;
    var age=Date.now()/1000-state.time;
    if(age>(state.phase==='wait'?45:600)){shown='';$('now').className='card now stopped';$('headline').textContent='No news from the test';
      $('detail').textContent='Maybe the black window was closed. Then start RUN_USRP_TEST.bat again. Or it stands still because somebody clicked into it. Then press Esc there. '+
        (state.report?'The report holds every finished round.':'There is no report yet.')}}
  function stayAwake(){ // a PC that goes to sleep would interrupt the test
    if(navigator.wakeLock&&document.visibilityState==='visible')navigator.wakeLock.request('screen').catch(function(){})}
  document.addEventListener('visibilitychange',stayAwake);stayAwake();
  (function poll(){var s=document.createElement('script');s.src='live.js?'+Date.now();s.onload=s.onerror=function(){s.remove();silent();setTimeout(poll,700)};document.head.append(s)})();
})();
