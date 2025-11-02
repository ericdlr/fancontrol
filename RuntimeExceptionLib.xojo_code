#tag Module
Protected Module RuntimeExceptionLib
	#tag Method, Flags = &h0
		Function Type(Extends e As RuntimeException) As Text
		  Dim t As Xojo.Introspection.TypeInfo = Xojo.Introspection.GetType(e)
		  If t <> Nil Then
		    Return t.FullName
		  Else
		    ' this should never happen...
		    Return "Ooops!"
		  End If
		End Function
	#tag EndMethod


End Module
#tag EndModule
