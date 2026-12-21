#include <Arduino.h>
#include <NimBLEDevice.h>
#include <Preferences.h>

// Verify GPIO36/37 availability before enabling on your board.
#ifndef RIGHT_TRIG
#define RIGHT_TRIG 36
#define RIGHT_ECHO 37
#endif
constexpr int motors[][2]={{6,7},{4,5},{17,18},{15,16}};
constexpr int trig[]={41,47,RIGHT_TRIG},echo[]={42,48,RIGHT_ECHO};
struct Command {
 uint8_t version,seq,mode;
 int8_t turn,speed,trim[4];
 uint8_t invert,target,index;
 int8_t value;
};
static_assert(sizeof(Command)==13);
Command cmd{};
SemaphoreHandle_t lock;
NimBLECharacteristic *telemetry;
Preferences prefs;
int8_t q[81]={};
bool dirty=false,connected=false;
uint32_t received=0,saved=0;
uint16_t ranges[3]={};
void halt(){
 cmd.mode=0;
 for(int i=0;i<8;i++) ledcWrite(i,0);
}
class RoverServer:public NimBLEServerCallbacks{
 void onConnect(NimBLEServer*) override{
  xSemaphoreTake(lock,portMAX_DELAY);
  halt();connected=true;
  xSemaphoreGive(lock);
 }
 void onDisconnect(NimBLEServer*) override{
  xSemaphoreTake(lock,portMAX_DELAY);
  halt();connected=false;
  xSemaphoreGive(lock);
  NimBLEDevice::startAdvertising();
 }
};
class Input:public NimBLECharacteristicCallbacks{
 void onWrite(NimBLECharacteristic* c) override{
  auto bytes=c->getValue();
  Command next{};
  if(bytes.size()==sizeof(next)) memcpy(&next,bytes.data(),sizeof(next));
  xSemaphoreTake(lock,portMAX_DELAY);
  if(!connected||next.version!=1||next.mode>3||abs(next.speed)>100||abs(next.turn)>100) halt();
  else{
   cmd=next;received=millis();
   if(!cmd.mode) halt();
   if(cmd.index<81 && q[cmd.index]!=cmd.value){
    q[cmd.index]=cmd.value;dirty=true;
   }
  }
  xSemaphoreGive(lock);
 }
};
void setup(){
 lock=xSemaphoreCreateMutex();
 for(int i=0;i<8;i++){
  ledcSetup(i,16000,8);
  ledcAttachPin(motors[i/2][i%2],i);
 }
 halt();
 for(int i=0;i<3;i++){pinMode(trig[i],OUTPUT);pinMode(echo[i],INPUT);}
 prefs.begin("autocar",false);
 prefs.getBytes("policy",q,sizeof(q));
 NimBLEDevice::init("AutoCar S3");
 auto server=NimBLEDevice::createServer();
 server->setCallbacks(new RoverServer());
 auto service=server->createService("bdfe0001-a6da-47dd-a014-e9fa31b0c517");
 auto input=service->createCharacteristic("bdfe0002-a6da-47dd-a014-e9fa31b0c517",NIMBLE_PROPERTY::WRITE_NR);
 input->setCallbacks(new Input());
 telemetry=service->createCharacteristic("bdfe0003-a6da-47dd-a014-e9fa31b0c517",NIMBLE_PROPERTY::NOTIFY);
 service->start();
 auto adv=NimBLEDevice::getAdvertising();
 adv->addServiceUUID(service->getUUID());
 adv->start();
}
void loop(){
 static int i=0;
 static uint32_t last=0;
 bool ping=millis()-last>=40;
 if(ping){
  last=millis();
  digitalWrite(trig[i],HIGH);delayMicroseconds(10);digitalWrite(trig[i],LOW);
  auto us=pulseIn(echo[i],HIGH,20000);
  ranges[i]=us?max(1,int(us/58)):0;
  i=(i+1)%3;
 }
 xSemaphoreTake(lock,portMAX_DELAY);
 if(millis()-received>350) halt();
 int y=cmd.speed,x=cmd.turn;
 bool invalid=!ranges[0]||!ranges[1]||!ranges[2];
 if(cmd.mode==2){
  if(invalid||cmd.target>2) halt();
  else{
   x=cmd.target==1?-40:cmd.target==2?40:0;
   y=x?0:constrain(y,0,45);
  }
 }
 if(y>0 && ranges[1]<18)y=0;
 if((x<0&&ranges[0]<12)||(x>0&&ranges[2]<12))x=0;
 for(int m=0;m<4;m++){
  int v=cmd.mode==3?(cmd.target==m+1?25:0):y+(m<2?x:-x);
  if(!cmd.mode)v=0;
  v=constrain(v,-100,100)*(100+constrain(cmd.trim[m],-25,25))/100;
  if(cmd.invert&(1<<m))v=-v;
  int pwm=min(255,abs(v)*255/100);
  ledcWrite(m*2+(v>=0),0);
  ledcWrite(m*2+(v<0),pwm);
 }
 uint8_t packet[13]={1,cmd.seq,cmd.mode};
 memcpy(packet+3,ranges,6);
 packet[9]=255; // battery unknown
 packet[10]=invalid;
 packet[11]=cmd.index;
 packet[12]=cmd.index<81?q[cmd.index]:0;
 bool send=connected&&ping&&!i;
 if(!cmd.mode&&dirty&&millis()-saved>30000){
  dirty=prefs.putBytes("policy",q,sizeof(q))!=sizeof(q);saved=millis();
 }
 xSemaphoreGive(lock);
 if(send){telemetry->setValue(packet,sizeof(packet));telemetry->notify();}
 delay(2);
}
