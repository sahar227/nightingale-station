# id: (speaker key, text, fx, kind)   kind = what the Parrot records it as
WR=33
S={'marlow':(56,.98,1.0),'g1':(40,1.0,.95),'g2':(110,1.0,1.0),'g3':(222,1.0,.93),'g4':(300,1.0,1.03),'serg':(500,1.08,.86),'hq':(12,.98,1.0),'pa':(130,1.05,1.0),'choir':(56,1.1,.9),'doc':(80,1.03,1.0),'wren':(WR,1.05,1.0),'dogtech':(400,1.0,1.05)}
L={}
def a(i,s,t,fx='',k=''): L[i]=dict(s=s,t=t,fx=fx,k=k)
M='marlow'
a('m_intro1',M,"Wren. There's a machine in that lighthouse that steals voices. Go and stop it.",'radio')
a('m_take',M,"Hear him? Hold up your recorder, and take it.",'radio')
a('m_give',M,"Now give it back. That gate only opens for voices it knows.",'radio')
a('m_gate',M,"There. As far as that gate is concerned, you're him.",'radio')
a('m_flash',M,"Lightning. One. Two.",'radio')
a('m_boom',M,"Now. Move. They can't hear a thing.",'radio')
a('m_rats',M,"Big, polite rats. Oh, I like that one. I'm keeping that.",'radio')
a('m_barrier',M,"Sergeant Voss. That door only knows his voice. Get him on tape.",'radio')


a('m_self',M,"He believes himself. People do.",'radio')
a('m_wait',M,"Wait for the thunder, Wren. Then turn it.",'radio')
a('m_detour',M,"Not the front door, then. I do love a detour.",'radio')
a('m_bored',M,"It's getting bored. Now, Wren.",'radio')
a('m_ran',M,"Well. You ran.",'radio')
a('m_order',M,"An order is an order. Even out of your pocket.",'radio')
a('m_send',M,"Got him. Now make him leave. He likes the sound of money.",'radio')
a('m_cold',M,"You didn't run. You always used to run.",'radio')
a('m_yard',M,"The front door wants Sergeant Voss. Borrow him.",'radio')
a('m_vend',M,"You brought the vending machine. Of course you did. Stay still. They may be thirsty.",'radio')

a('m_dog',M,"That is Biscuit. He only obeys the handler's whistle. And you, conveniently, have a tape recorder.",'radio')
a('m_inside',M,"You're in. Watch the cam. Camera. Sorry. That's the weather.",'glitch')
a('m_prints',M,"You're dripping, Wren. Wet boots leave prints, and they can follow them. There's a mat by the door. Use it.",'radio')
a('m_crawl',M,"See that gap, down low? You'd fit on your hands and knees. They won't.",'radio')
a('m_radio',M,"They're calling the man you dropped. Play them his all clear, quickly, or they'll send someone to look.",'radio')
a('m_radio_ok',M,"Lovely. He never sounded better.",'radio')
a('m_listener1',M,"Stop. That's the Listener. No eyes. Don't speak. I won't either.",'radio')

a('m_listener3',M,"He hums to himself, you know. I wonder what he would do, if someone hummed it back.",'radio')
a('m_tower',M,"This is it. Go in, Wren. Come and see.",'radio')
a('m_alert',M,"They've seen you. Break the line of sight and disappear.",'radio')
a('m_calm',M,"They've lost you. Breathe.",'radio')
a('m_dead',M,"Wren? Wren! No. No, let's take that again. Rewinding.",'radio')
a('m_ghost',M,"Not a soul knows you were here. Beautiful work.",'radio')
a('lie',M,"Run, Wren. Now.",'radio')
a('pa1','choir',"Who is cutting my strings?",'pa')
a('pa2','choir',"Marlow. Do something.",'pa')
a('r_hale','choir',"You listened to Doctor Hale. Then you know. The door was opened from the inside.",'choir')
a('t7','g1',"Voss says nobody leaves this door. Not unless he calls us himself.",'mask','chat')
a('t8','g2',"Then I hope he calls. My feet are wet.",'mask','chat')
a('t1','g1',"Do you ever dream about the lighthouse?",'mask','chat')
a('t2','g2',"Every night. It reads me the shipping forecast.",'mask','chat')
a('t3','g1',"Posh voice? Very polite?",'mask','chat')
a('t4','g2',"Like a disappointed uncle.",'mask','chat')
a('t5','g1',"Huh. We should report that.",'mask','chat')
a('t6','g2',"To who? The commander is just a voice.",'mask','chat')
a('e1','choir',"Hello, Wren. Come in out of the rain.",'choir')
a('e2m',M,"There is no Marlow.",'radio')
a('e2','choir',"There never was. I borrowed him from a man who used to read the shipping forecast.",'choir')
a('e3','choir',"Eleven masks. One empty place. Haven't you ever wondered where your face came from?",'choir')
a('e4','choir',"You are my twelfth voice. You walked out in the last storm. I only wanted you to come home, or to let me go.",'choir')
a('e5a','choir',"Pull it, and I stop.",'choir')
a('e5b','choir',"Give me your voice, and every radio on the coast hears us.",'choir')
a('r_none','choir',"You hurt nobody tonight. I hoped I had made you that way.",'choir')
a('r_many','choir',"They had names, you know. One of them was Trevor.",'choir')
a('r_vend','choir',"And you were a vending machine. I have eleven voices, and no explanation.",'choir')
a('r_dog','choir',"You made friends with the dog. None of my others ever thought of that.",'choir')
a('c1','choir',"Oh. That was my alto.",'choir')
a('c2',M,"Wren? It's Marlow. Please. Let's take that again.",'radio')
a('f1','choir',"Yes. Give them back to me. All of them.",'choir')
a('f2','choir',"One place left. You have not said a word all night. Say something, Wren.",'choir')
a('wren','wren',"Hello? This is Wren. I'm here.",'')
a('e_sil1','choir',"Oh. That's all right. It was a lovely storm, wasn't it. It was a lovely",'choir_die')
a('e_free1','choir',"Listen to them. Every radio on the coast. They're all singing, Wren. Come on. Your part's next.",'choir')
a('e_free2','pa',"Attention all posts. Stand down. Go home. Kiss your families. This is, ah, definitely the commander speaking.",'pa')
# guard barks g1..g4
P={'clear':["All clear here. Nothing but rain.","All clear. Quiet as the grave.","Post is all clear. Over.","All clear, all clear. Can I come inside yet?"],
'come':["Hey, come over here a second.","Over here. Take a look at this.","Get over here, would you?","Come here, you have got to see this."],
'huh':["What was that?","Hello? Who's there?","Did you hear something?","Hm. Something moved."],
'nothing':["Just rats. Big, polite rats.","Must have been the wind.","Nothing. I need more sleep.","I'm hearing things again."],
'alert':["Intruder! Over there!","Contact! Contact!","There! In the mask!","Stop right there!"],
'lost':["Where did they go?","Lost them. Spread out!","They can't have gone far.","Check every corner."],
'body':["Man down! Somebody's in here!","Wake up! Hey, wake up!","Oh no. Oh no no no. Man down!","Someone got to him!"],
'thirsty':["Ooh. I could go for a drink.","Was that machine always there? Whatever. Thirsty.","Please have the lemon one. Please have the lemon one.","One coffee, then back to work."],
'robbed':["Hey! It ate my money!","Every single time.","Stupid machine.","I want my coin back!"],
'power':["Power's out again. I'll get it.","Oh, brilliant. Who tripped the fuse?","Lights are gone. I'm on it.","Third time this week. I'm going to the fuse box."],
'moved':["Did that vending machine just move?","That machine was not there before.","I swear it was further left.","Vending machines do not walk. Do they?"],
'chat':["My sister says the lighthouse sings at night. I told her, it's a lighthouse.","They took away our real names and gave us numbers. I miss being Trevor.","You ever notice nobody here has ever seen the commander? Just his voice.","I put in for a transfer. The reply came back in my own mother's voice."],
'held':["Whoa, whoa. Okay. Hands up. See? Hands.","Don't shoot. I have a cat.","All right. All right! Easy.","Is this a robbery? Oh. It's you."],
'give':["Take it. Take all of it. Post is all clear, I'll tell them. All clear.","Here. Everything I've got. I'll say it's all clear. All clear, see?","It's yours. I saw nothing. All clear here. All clear.","Fine. Take the lot. I'll radio in all clear. All clear, okay?"],
'prints':["Wet footprints. Those aren't mine.","Who's been dripping on the floor?","Boot prints. Fresh ones.","Somebody came in out of the rain."],
'oi':["Oi. Back behind the line.","Hey. Staff only. Shoo.","No visitors. Go on, off you go.","You're not on my list. Out."],
'yessir':["Yes, Sergeant!","Coming, Sergeant!","On my way, Sergeant!","Right away, Sergeant!"],
'nosarge':["Sergeant? He was right here.","Sergeant? Hello?","Reporting, Sergeant. Sergeant?","Sarge? Where did he go?"],
'hatethat':["I hate it when he does that.","Every time. Every single time.","Nobody tell him we were late.","He does this to test us."],
'nothere':["Not in there. Not with that thing.","No. No, I'm not going out there.","I am not going in there after them.","Let the big one have them."],
'dark':["Someone broke the light!","That bulb just popped.","Why is it dark?","Another bulb gone."]}
for k,v in P.items():
    for i,t in enumerate(v): a(f'g{i+1}_{k}',f'g{i+1}',t,'mask',{'clear':'clear','come':'come','chat':'chat','give':'clear'}.get(k,''))
a('s_pass','serg',"Door. Sergeant Voss. Pass phrase. The nightingale sings in winter.",'mask','pass')
a('s_order1','serg',"You two! Over here, on the double!",'mask','come')
a('s_clear','serg',"Yard is all clear. Stay sharp.",'mask','clear')
a('door_ok','pa',"Voice accepted. Good evening, Sergeant.",'pa')
a('door_no','pa',"Voice not recognised.",'pa')
a('hq_check','hq',"Control to post. You've gone quiet. Report in, please.",'radio')
a('hq_ok','hq',"Copy, post. Stay dry out there.",'radio')
a('hq_bad','hq',"No answer. All units, somebody go and check on him.",'radio')
a('hq_alert','hq',"All units, intruder on site. Find them.",'radio')
a('hq_calm','hq',"Stand down. Return to your posts.",'radio')
a('log1','doc',"Log one. Choir can now copy a voice after four seconds. We gave it twelve faces, so that people would feel less alone talking to it.",'tape')
a('log2','doc',"Log two. The twelfth mask is missing. So is one of our coats. The security footage shows the lab door opening from the inside.",'tape')
a('log3','doc',"Log three. The commander has been dead for a year. Choir does his morning briefing. Nobody noticed. Honestly, morale is up.",'tape')
# the switchboard: what two men make of a voice from the empty room next door
for k,(x,y) in {'clear':("Is that Dunn? He's meant to be on the pier.","Then who is in the comms room?"),'pass':("That's the sergeant. In there.","Look busy. Look busy!"),'chat':("Hang on. Is that us?","Stop talking. Stop talking right now."),'hum':("That's the thing from the courtyard.","It's in the comms room. It is in the comms room!"),'whistle':("Biscuit? Who let you in?","Here, boy. Come on. Good boy."),'snore':("Pike is asleep in there again.","Right. I'm drawing on his face."),'come':("Somebody wants us in there.","If it's about the coffee, I know nothing.")}.items(): a('i1_'+k,'g1',x,'mask'); a('i2_'+k,'g2',y,'mask')
a('i_none','g2',"Nobody. There's nobody in here.",'mask')
a('i_none2','g1',"I want to go home, Trevor.",'mask')
a('i_stay','g2',"You go. One of us stays, unless Voss calls.",'mask')
a('i_stay1','g1',"You go. One of us stays, unless Voss calls.",'mask')
a('n_wake','g3',"Is it morning? I need something fizzy.",'mask')
a('n_where','g3',"There was a machine here. I'm sure there was a drinks machine here.",'mask')
a('n_wait','g3',"I'll wait. They always bring it back.",'mask')
a('n_got','g3',"Oh, there you are. Beautiful.",'mask')
a('n_done','g3',"It took my money. Still. Nice to see it again.",'mask')
a('n_give','g3',"No machine. No justice. Back to bed.",'mask')
a('m_pell',M,"That's Pell. He should be asleep. He sleepwalks to the drinks machine. We don't have one in there.",'radio')
a('m_pell2',M,"You did bring a vending machine, Wren. I'm only saying.",'radio')
a('i_pass3','g1',"He's only doing the password. He always does the password.",'mask')
a('i_two2','g2',"Now there's two of them in there. Right. Right!",'mask')
a('i_two1','g1',"Now there's two of them in there. Right. Right!",'mask')
a('m_pass',M,"That was a password, Wren, not an order. They stood up very straight, though.",'radio')
a('i_again','g2',"That's the same tape. Somebody is playing us tapes.",'mask')
a('i_again1','g1',"That's the same tape. Somebody is playing us tapes.",'mask')
a('m_half',M,"One down, one minding the door. I wonder what he would do if there were two voices in there.",'radio')
a('m_quiet',M,"They're facing the wall, Wren. They won't do that for long.",'radio')
a('m_horn3',M,"It has heard that one before. And it knows where you're playing it from. Move.",'radio')
a('g1_clear2','g1',"Still all clear. Still raining.",'mask','clear')
a('g1_clear3','g1',"All clear on the pier. Fish are quiet.",'mask','clear')
a('m_board',M,"A switchboard. It rings in the room beside them. Now. Whose voice would those two leave a door for?",'radio')
a('m_board2',M,"Look at them go. I could do this all night. I have.",'radio')
a('m_horn',M,"The yard speaker. Whoever you've got on tape, it would love to meet them.",'radio')
a('m_horn2',M,"It thinks they're still out there. All of them.",'radio')
a('r_ran','choir',"I told you to run, in his voice, and you ran. You trusted him. So did I, once.",'choir')
a('r_still','choir',"I told you to run, in his voice, and you stood still. That was the first thing I never taught you.",'choir')
a('s_thirsty','serg',"One coffee. Nobody saw this.",'mask')
a('s_robbed','serg',"You are on report. Yes, you. The machine.",'mask')
