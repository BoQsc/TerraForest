# SPDX-License-Identifier: 0BSD
"""Bounded localhost UDP impairment around unmodified ENet datagrams.

No protocol decoder, source copy, export or save access. Each link owns two
sockets, one thread and at most512 datagrams/2MiB; all are released after exit.
The enclosing admitted session runner owns evidence and process lifetimes.
"""
import heapq
import json
import random
import select
import socket
import threading
import time


class FaultLink:
    def __init__(self, server_port, role, control):
        self.front=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        self.back=socket.socket(socket.AF_INET,socket.SOCK_DGRAM)
        self.front.bind(('127.0.0.1',0));self.back.bind(('127.0.0.1',0))
        self.front.setblocking(False);self.back.setblocking(False)
        self.port=self.front.getsockname()[1];self.server=('127.0.0.1',server_port)
        self.client=None;self.role=role;self.control=control
        self.random=random.Random(17 if role=='writer' else 23)
        self.queue=[];self.queued_bytes=0;self.serial=0
        self.profile=-1;self.settings={};self.blackout_until=0;self.blackout_seen=False;self.next_control=0
        self.restored=False
        self.stats=dict(received=0,delivered=0,shaped=0,dropped=0,duplicated=0,blackout_dropped=0,
                        payload_bytes=0,ipv4_udp_bytes=0,max_datagram=0,queue_peak=0,bytes_peak=0,profiles=[],max_delivery_lateness_ms=0)
        self.stop_event=threading.Event();self.error=None
        self.thread=threading.Thread(target=self._loop,name='M06 UDP '+role,daemon=True)
        self.thread.start()

    def _controls(self,now):
        if now<self.next_control:return
        self.next_control=now+.02
        for index in range(self.profile+1,3):
            path=self.control/f'fault_profile_{index}.json'
            if not path.is_file():break
            data=json.loads(path.read_text())
            if not (0<=data['rtt_ms']<=200 and 0<=data['jitter_ms']<=20 and
                    0<=data['loss']<=.05 and 0<=data['duplicate']<=.05):
                raise ValueError('Fault profile exceeds declared bounds')
            self.settings=data;self.profile=index;self.stats['profiles'].append(data)
        blackout=self.control/'fault_blackout.json'
        if not self.restored and (self.control/'fault_restore.json').is_file():
            self.settings={};self.restored=True;self.stats['restored_local_link']=True
        if self.role=='writer' and not self.blackout_seen and blackout.is_file():
            duration=json.loads(blackout.read_text())['up_msec']
            if not 0<duration<=3000:raise ValueError('Blackout exceeds three seconds')
            self.blackout_until=now+duration/1000;self.blackout_seen=True

    def _schedule(self,sender,target,data,now):
        if len(self.queue)>=512 or self.queued_bytes+len(data)>2*1024**2:
            raise RuntimeError('Bounded UDP impairment queue exhausted')
        delay=self.settings.get('rtt_ms',0)/2000
        jitter=self.random.uniform(-1,1)*self.settings.get('jitter_ms',0)/1000
        self.serial+=1
        heapq.heappush(self.queue,(now+max(0,delay+jitter),self.serial,sender,target,data))
        self.queued_bytes+=len(data)
        self.stats['queue_peak']=max(self.stats['queue_peak'],len(self.queue))
        self.stats['bytes_peak']=max(self.stats['bytes_peak'],self.queued_bytes)

    def _received(self,channel,data,address,now):
        if address[0]!='127.0.0.1':return
        if channel is self.front:
            self.client=address;sender=self.back;target=self.server
        else:
            if address!=self.server or self.client is None:return
            sender=self.front;target=self.client
        self.stats['received']+=1;self.stats['payload_bytes']+=len(data)
        self.stats['ipv4_udp_bytes']+=len(data)+28
        if self.settings:self.stats['shaped']+=1
        self.stats['max_datagram']=max(self.stats['max_datagram'],len(data))
        if channel is self.front and now<self.blackout_until:
            self.stats['blackout_dropped']+=1;return
        # A deterministic three-datagram burst supplements independent loss.
        burst=self.settings.get('bursts',False) and self.stats['received']%97 in (0,1,2)
        if burst or self.random.random()<self.settings.get('loss',0):
            self.stats['dropped']+=1;return
        self._schedule(sender,target,data,now)
        if self.random.random()<self.settings.get('duplicate',0):
            self.stats['duplicated']+=1;self._schedule(sender,target,data,now+.003)

    def _loop(self):
        try:
            while not self.stop_event.is_set():
                now=time.monotonic();self._controls(now)
                while self.queue and self.queue[0][0]<=now:
                    due,_,sender,target,data=heapq.heappop(self.queue);self.queued_bytes-=len(data)
                    self.stats['max_delivery_lateness_ms']=max(self.stats['max_delivery_lateness_ms'],1000*(now-due))
                    try:sender.sendto(data,target);self.stats['delivered']+=1
                    except ConnectionResetError:pass # Departed owned ENet socket.
                readable,_,_=select.select([self.front,self.back],[],[],.002)
                for channel in readable:
                    try:data,address=channel.recvfrom(65536)
                    except (BlockingIOError,ConnectionResetError):continue
                    self._received(channel,data,address,time.monotonic())
        except Exception as error:self.error=repr(error)

    def close(self):
        self.stop_event.set();self.thread.join(timeout=2)
        if self.thread.is_alive():self.error='UDP impairment thread failed to stop'
        self.front.close();self.back.close()
        self.queue.clear();self.queued_bytes=0
        return dict(role=self.role,error=self.error,**self.stats)
