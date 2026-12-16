//=============================================================================
// CD_WebFileCounter
// Counts the bytes of a file in KFGame/Web: the native IncludeBinaryFile hands
// the file to the SendBinary event in parts, and this one only adds them up.
// Used to send Content-Length with pictures (CD_GuideWeb.SendImage): the KF2
// image server sends none, and the game's picture downloader
// (KFHTTPImageDownloader) fails without it.
//=============================================================================
class CD_WebFileCounter extends WebResponse;

var int Total;

event SendBinary(int Count, byte B[255])
{
	Total += Count;
}

event SendText(string Text, optional bool bNoCRLF)
{
}
