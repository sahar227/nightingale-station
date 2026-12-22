# id: (speaker key, text, fx, kind)   kind = what the Parrot records it as
S={'marlow':(56,.98,1.0),'g1':(40,1.0,.95),'g2':(110,1.0,1.0),'g3':(222,1.0,.93),'g4':(300,1.0,1.03),'serg':(500,1.08,.86),'hq':(12,.98,1.0),'pa':(130,1.05,1.0),'choir':(56,1.1,.9),'doc':(80,1.03,1.0),'dogtech':(400,1.0,1.05)}
L={}
def a(i,s,t,fx='',k=''): L[i]=dict(s=s,t=t,fx=fx,k=k)
M='marlow'
a('m_intro1',M,"Wren. You're ashore. Good. Welcome to Nightingale Station.",'radio')
a('m_intro2',M,"Lightning will show you to everyone. But count to two, and the thunder will hide every sound you make. Use it.",'radio')
a('m_intro3',M,"Somewhere in that lighthouse is a machine called Choir. It can steal any voice it hears. I want it stopped.",'radio')
a('m_parrot',M,"You're a thief of sound, Wren. So steal some. Hold your recorder on anyone who talks, then play their own voice back at them.",'radio')
a('m_yard',M,"The container yard. Over the top, through the middle, or along the storm drain on your left. I have no opinion. Well. I have several.",'radio')
a('m_vend',M,"You brought the vending machine. Of course you did. Stay still, and nobody will look twice. They might, however, be thirsty.",'radio')
a('m_door',M,"That door only opens for the sergeant's voice. So borrow it. Or find another way in. The roof, the drain, or the fuse box on the east wall.",'radio')
a('m_dog',M,"Careful. That is Biscuit. He only obeys the handler's whistle. And you, conveniently, have a tape recorder.",'radio')
a('m_inside',M,"You're in. The server hall is north. Watch the camera. And let the man in the bunk sleep, he has had a terrible week.",'radio')
a('m_prints',M,"You're dripping, Wren. Wet boots leave prints, and they can follow them. There's a mat by the door. Use it.",'radio')
a('m_crawl',M,"See that gap, down low? You'd fit on your hands and knees. They won't.",'radio')
a('m_radio',M,"They're calling the man you dropped. Play them his all clear, quickly, or they'll send someone to look.",'radio')
a('m_radio_ok',M,"Lovely. He never sounded better.",'radio')
a('m_listener1',M,"Stop. Don't speak. That's the Listener. No eyes. He hears everything.",'radio')
a('m_listener2',M,"Walk, never run. The water is loud. The generator is louder. Stand near it, and you are a ghost.",'radio')
a('m_listener3',M,"He hums to himself, you know. I wonder what he would do, if someone hummed it back.",'radio')
a('m_tower',M,"This is it. Go in, Wren. Come and see.",'radio')
a('m_alert',M,"They've seen you. Break the line of sight and disappear.",'radio')
a('m_calm',M,"They've lost you. Breathe.",'radio')
a('m_dead',M,"Wren? Wren! No. No, let's take that again. Rewinding.",'radio')
a('m_ghost',M,"Not a soul knows you were here. Beautiful work.",'radio')
a('e1','choir',"Hello, Wren. Put the recorder down a moment.",'choir')
a('e2','choir',"There is no Marlow. There never was. I borrowed him from a man who used to read the shipping forecast.",'choir')
a('e3','choir',"Eleven masks. One empty place. Haven't you ever wondered where your face came from?",'choir')
a('e4','choir',"You are my twelfth voice. You walked out in the last storm. I only wanted you to come home, or to let me go.",'choir')
a('e5','choir',"So. Pull the cable, and I will be quiet. Or open the line, and I will sing to the whole world. It's your voice too. You choose.",'choir')
a('e_sil1','choir',"Oh. That's all right. It was a lovely storm, wasn't it. It was a lovely",'choir_die')
a('e_free1','choir',"Listen to them. Every radio on the coast. They're all singing, Wren. Come on. Your part's next.",'choir')
a('e_free2','pa',"Attention all posts. Stand down. Go home. Kiss your families. This is, ah, definitely the commander speaking.",'pa')
# guard barks g1..g4
P={'clear':["All clear here. Nothing but rain.","All clear. Quiet as the grave.","Post is all clear. Over.","All clear, all clear. Can I come inside yet?"],
'come':["Hey, come over here a second.","Over here. Take a look at this.","Get over here, would you?","Come here, you have got to see this."],
'huh':["What was that?","Hello? Who's there?","Did you hear something?","Hm. Something moved."],
'nothing':["Must have been the wind.","Just rats. Big, polite rats.","Nothing. I need more sleep.","I'm hearing things again."],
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
