class CD_HTTPRequestHandler extends object
	config( CDEvolved );

`include(CD_Log.uci)

//var config string token;

// Base URL of the match record server, ending with a slash (for example
// https://example.com/api/). Empty by default: CD Evolved sends nothing until a
// server owner sets their own record server in KFCDEvolved.ini.
// The upstream Combined Edition server is never used.
var config string RecordServerURL;

public function bool HasRecordServer(){
	return RecordServerURL != "";
}

public function CheckStatus(){
	Get("status", CommonResponse);
}

public function PostRecord(MatchInfo MI, array<UserStats> USArray){
	local JsonObject Json;
	local string body;

	Json = class'CD_Object'.static.GetJsonForRecord(MI, USArray);
	body = class'CD_Object'.static.EncodeJsonIncludingList(Json);
	Post("records", body , CommonResponse);
}

private function Get(string uri, delegate<HttpRequestInterface.OnProcessRequestComplete> response){
	if(response == None){
		`cdlog("Delegate is invalid");
		return;
	}
	if(!HasRecordServer()){
		`cdlog("Record server is not set (RecordServerURL); nothing was sent");
		return;
	}
	`cdlog("get status");

	if (class'HttpFactory'.static.CreateRequest()
		.SetURL(RecordServerURL $ uri)
		.SetVerb("GET")
		.SetProcessRequestCompleteDelegate(response)
		.ProcessRequest()){
		`cdlog("Succeeded to send request");
	} else {
		`cdlog("Failed to send request");
	}
}

private function Post(string uri, string body , delegate<HttpRequestInterface.OnProcessRequestComplete> response){
	if(!HasRecordServer()){
		`cdlog("Record server is not set (RecordServerURL); the match record was not sent");
		return;
	}
	if (class'HttpFactory'.static.CreateRequest()
		.SetURL(RecordServerURL $ uri)
		.SetVerb("POST")
		.SetHeader("Content-Type", "application/json")
		.SetContentAsString(body)
		.SetProcessRequestCompleteDelegate(response)
		.ProcessRequest()){
		`cdlog("Succeeded to send request");
	} else {
		`cdlog("Failed to send request");
	}
}

private function CommonResponse(HttpRequestInterface OriginalRequest, HttpResponseInterface Response, bool bDidSucceed){
	local String Payload;

	if (Response != None)
	{
		`cdlog("Response Code="@Response.GetResponseCode());

		Payload = Response.GetContentAsString();
		LogPayload(Payload);
	}
}

private function LogPayload(string Payload){
	local int PayloadIndex;

	if (Len(Payload) > 1024)
	{
		PayloadIndex = 0;
		`cdlog("Payload:");
		while (PayloadIndex < Len(Payload))
		{
			`cdlog("    "@Mid(Payload, PayloadIndex, 1024));
			PayloadIndex = PayloadIndex + 1024;
		}
	}
	else
	{
		`cdlog("Payload:"@Payload);
	}
}