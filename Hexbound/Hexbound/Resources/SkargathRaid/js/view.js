// Reads the page's markup (the template in index.html) and hands it to React:
// {{value}}, <sc-if value>, <sc-for list as>. What the prototype's canvas did for it.
(() => {
window.DCLogic=class extends React.Component{constructor(p){super(p);this.state={}}render(){return window.__tpl(this.renderVals())}};
const get=(p,s)=>{p=p.trim();if(p==='true')return true;if(p==='false')return false;let v=s;for(const k of p.split('.')){if(v==null)return undefined;v=v[k]}return v};
const sub=(t,s)=>{const m=/^\{\{([^}]+)\}\}$/.exec(t);return m?get(m[1],s):t.replace(/\{\{([^}]+)\}\}/g,(_,p)=>{const v=get(p,s);return v==null?'':v})};
const sty=(t)=>{const o={};t.split(/;(?![^(]*\))/).forEach(d=>{const i=d.indexOf(':');if(i<0)return;let k=d.slice(0,i).trim();const v=d.slice(i+1).trim();if(k&&!k.startsWith('--'))k=k.replace(/^-webkit-/,'Webkit-').replace(/-([a-z])/g,(_,c)=>c.toUpperCase());o[k]=v});return o};
const conv=(n,s,key)=>{if(n.nodeType===3){if(!n.data.trim())return n.data.includes('\n')?null:n.data;return n.data.split(/(\{\{[^}]+\}\})/).map(x=>x.startsWith('{{')?sub(x,s):x)}
 if(n.nodeType!==1)return null;const T=n.localName,A={};for(const a of n.attributes)A[a.name]=a.value;const kids=(q)=>[...n.childNodes].map((c,i)=>conv(c,q,i));
 if(T==='sc-if')return get(A.value.slice(2,-2),s)?React.createElement(React.Fragment,{key},...kids(s)):null;
 if(T==='sc-for'){const L=get(A.list.slice(2,-2),s)||[];return React.createElement(React.Fragment,{key},L.map((it,i)=>React.createElement(React.Fragment,{key:i},...kids({...s,[A.as]:it,$index:i}))))}
 const P={key};for(const k in A){let v=sub(A[k],s);if(k==='style')P.style=sty(v);else if(k==='class')P.className=v;else if(k==='ref'){P.ref=v}else if(k==='onclick')P.onClick=v;else if(k==='viewbox')P.viewBox=v;else if(/^(aria|data)-/.test(k))P[k]=v;else P[k.replace(/-([a-z])/g,(_,c)=>c.toUpperCase())]=v}
 return /^(img|br|input)$/.test(T)?React.createElement(T,P):React.createElement(T,P,...kids(s))};
window.HXView = (tpl) => { const root = tpl.content; return (v) => React.createElement(React.Fragment, null, ...[...root.childNodes].map((c, i) => conv(c, v, i))); };
})();
