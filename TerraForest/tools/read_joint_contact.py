# SPDX-License-Identifier: 0BSD
"""Validate the sealed JC2 counters against the per-step active forest."""
import json
import math

from run_resident_contact_cases import require

ENABLED=('coupled','partial_coupled')
MODES=('control','partial_control',*ENABLED)
COUNTS=('bound','frames','first','last','partial_frames','first_partial','last_partial',
        'after_partial','peak_active','union_actors','supported_frames','islands','nodes','edges',
        'components','singles','partial','interfaces','ground','free_ends','velocity','position',
        'split','solves','points','reactions','projections','loaded','vertices')
ERRORS=('gap_in','gap_out','depth_in','depth_out','shift','closing','pin_error','linear_error',
        'angular_error','energy_gain','horizontal_error','downward','normal')
FIELDS=('nodes','edges','components','singles','partial','ground','interfaces','free_ends',
        'solves','reactions','projections')


def lines(log,prefix):
    return [json.loads(row[len(prefix):]) for row in log.splitlines() if row.startswith(prefix)]


def history(log):
    rows=lines(log,'TF_CONTACT_HISTORY ')
    require(len(rows)==1 and isinstance(rows[0],list),'Missing or duplicate active-step observations')
    return rows[0]


def traversal(log):
    return [row[:14]+row[15:] for row in history(log)]


def count(x):
    return type(x) is int and x>=0


def real(x):
    return type(x) in (float,int) and math.isfinite(x)


def validate_history(rows,t):
    require(0<len(rows)==t['frames']<=t['bound']<=t['spaces'] and len(rows)<=1082,
            'Invalid number of observed islands')
    last=0
    partial=[]
    supported=0
    for row in rows:
        require(isinstance(row,list) and len(row)==16 and all(map(count,row[:12])) and
                all(real(x) and 0<=x<=t['slop']+1e-5 for x in row[12:14]) and count(row[14]) and
                len(row[15])==8 and all(count(x) and x<=15 for x in row[15]),'Invalid active-step row')
        frame,n,e,c,s,p,g,links,ends,solves,reactions,projections=row[:12]
        require(last<frame and 0<n==sum(row[15])<=120 and n==e+c and 0<c<=n and
                s<=p<=c and n>=15*(c-p)+s+2*(p-s) and n<=15*(c-p)+s+14*(p-s) and
                ends<=links and solves<=16*(c-s) and projections<=8*c and
                (not reactions or (solves and g)), 'Incomplete or invalid island ownership')
        last=frame
        if p:
            partial.append(frame)
        supported+=bool(reactions)
    require((t['first'],t['last'])==(rows[0][0],last) and t['peak_active']==max(r[1] for r in rows)==120
            and t['union_actors']==255 and t['supported_frames']==supported,'Different active coverage')
    require(t['partial_frames']==len(partial) and t['first_partial']==(partial[0] if partial else 0)
            and t['last_partial']==(partial[-1] if partial else 0)
            and t['after_partial']==sum(r[0]>t['first_partial'] and not r[5] for r in rows if partial),
            'Changed partial-wake coverage')
    for i,k in enumerate(FIELDS,1):
        require(t[k]==sum(r[i] for r in rows)*(24 if k=='partial' else 1),'Wrong count for '+k)
    require(sum(r[14] for r in rows)==sum(t['ns'][1:4]) and max(r[14] for r in rows)==t['ns'][4] and
            all(math.isclose(max(r[i] for r in rows),t[k],rel_tol=1e-7,abs_tol=1e-10)
                for i,k in [(12,'gap_out'),(13,'depth_out')]),'Independent step totals differ')


def report(log,t,mode):
    active=mode in ENABLED
    require(mode in MODES and t.get('version')==2 and t.get('active')==int(active)
            and count(t.get('spaces')) and t['spaces']>0 and count(t.get('fault')) and
            count(t.get('fault_frame')) and t['fault']==t['fault_frame']==0 and
            count(t.get('bytes')) and 0<t['bytes']<256*1024,'Fault or wrong JC2 solver')
    require(all(count(t.get(k)) for k in COUNTS) and len(t.get('ns',[]))==5 and all(map(count,t['ns']))
            and all(real(t.get(k)) and t[k]>=0 for k in ERRORS)
            and all(real(t.get(k)) for k in ('plane_min','plane_max','slop','work')),
            'Invalid JC2 measurements')
    if not active:
        require(not any(t[k] for k in (*COUNTS,*ERRORS,'work','slop','plane_min','plane_max'))
                and not any(t['ns']) and 'TF_CONTACT_HISTORY ' not in log,'Intervention in reference')
        return t
    require(0<t['frames']<=t['islands']<=t['components'] and t['nodes']==t['edges']+t['components']
            and t['velocity']==16*t['islands'] and t['position']==8*t['islands']
            and t['split']%24==0 and t['split']<=24*t['islands'] and all(t['ns'])
            and t['reactions']<=t['points'] and (t['normal']>0)==(t['reactions']>0)
            and t['loaded']<=t['projections'] and t['vertices']>0 and t['interfaces']>0,
            'Lost engine iteration or coverage')
    require(math.isclose(t['slop'],.02,abs_tol=1e-7) and abs(t['plane_max'])<1e-5
            and -0.12001<=t['plane_min']<=t['plane_max'] and
            max(t['gap_out'],t['depth_out'])<=t['slop']+1e-5 and t['pin_error']<1e-4 and
            max(t[k] for k in ('linear_error','angular_error','energy_gain','horizontal_error','downward'))<1e-5
            and t['work']<=0,'Unbalanced solve, support violation or unexpected plane')
    validate_history(history(log),t)
    return t


def check_run(log,t,mode,room,data):
    if mode.startswith('partial_'):
        require(room=='ground_pile' and lines(log,'PHYSICAL_PARTIAL ')==
                ([[722,727,6,'Head',1]] if data['steps']>722 or len(data['cases'])>1 else []),
                'Unexpected initial single-body wake')
    else:
        require('PHYSICAL_PARTIAL ' not in log,'Changed standard push')
    if mode not in ENABLED:
        return
    if room=='pile':
        require(t['solves']>0 and t['reactions']>0 and t['work']<0,
                'Elevated pile did not exercise the constrained normal')
    if data['failure']:
        return
    rows=history(log)
    require(abs(t['plane_min']+.12)<1e-5 and any(r[0]>=967 for r in rows)
            and any(727<=r[0]<967 for r in rows),'Missing active push or floor withdrawal')
    if mode=='partial_coupled':
        wake=[r for r in rows if 727<=r[0]<967]
        require(wake[0][0]==727 and wake[0][5] and wake[0][1]<120 and
                any(r[1]>wake[0][1] for r in wake[1:]) and t['after_partial']>0,
                'Partial wake did not propagate and rejoin')
