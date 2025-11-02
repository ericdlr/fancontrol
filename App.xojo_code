#tag Class
Protected Class App
Inherits ConsoleApplication
	#tag Event
		Function Run(args() as String) As Integer
		  App.Log System.LogLevelNotice, "Launching Fan Control..."
		  
		  // Handle the arguments
		  For Each element As String In args
		    
		    Print element
		    
		  Next
		  
		  // -- Create the constants --
		  Const kTempHysteresis = 10
		  Const kFanOffIndex = 0
		  Const kFanFullSpeedIndex = 4
		  Const kReturnCodeNoShell = 1
		  Const kReturnCodeCantSetupPWM = 2
		  Const kReturnCodeCantDaemonize = 3
		  Const kReturnCodeCantReadTemp = 4
		  
		  // -- Build the temperature steps --
		  Dim theDutyCycles() As Integer = Array( 0, 30, 50, 75, 100 )
		  Dim theTemperatures() As Integer = Array( 55, 60, 65, 70, 75 )
		  Dim theFanState As Integer
		  Dim theUpperTemp As Integer = theTemperatures( theFanState )
		  Dim theLowerTemp As Integer = theUpperTemp - kTempHysteresis
		  Dim theCPUTemp As Integer
		  
		  // -- Creating the command shell --
		  pShell = New Shell
		  If pShell Is Nil Then
		    // It can't work without a shell to pilot the PWM
		    App.Log System.LogLevelError, "Can't initialize the shell. Exiting.", CurrentMethodName
		    Return 1
		    
		  End If
		  
		  // -- Setting up the pwm --
		  If Not SetupPwm Then
		    // An error occurred while setting up the hardware PWM
		    // Without it we can't go any further
		    App.Log System.LogLevelError, "Can't setup PWM. Exiting.", CurrentMethodName
		    
		    Return 2
		    
		  End If
		  
		  // -- Start the fan full speed for 2 secs for user feedback --
		  App.Log System.LogLevelInformation, "Setting the fan to full speed for 2 secs...", CurrentMethodName
		  SetFanSpeed 100
		  App.DoEvents( 2000 )
		  SetFanSpeed 0
		  
		  App.Log System.LogLevelInformation, "Initializing done.", CurrentMethodName
		  
		  // -- We are GO for daemonize --
		  #If Not DebugBuild Then
		    App.Log System.LogLevelInformation, "Daemonizing Fan control..."
		    
		    If Not App.Daemonize Then
		      // Couldn't daemonize the app
		      // An undaemonized ( is that a word? ) daemon is useless.
		      App.Log System.LogLevelError, "Could not daemonize the application.", CurrentMethodName
		      Return 3
		      
		    Else
		      App.Log System.LogLevelSuccess, "Daemonization OK."
		      
		    End If
		    
		  #EndIf
		  
		  // -- Let's go for a long ride
		  Do
		    // Read the CPU temperature
		    If Not ReadCPUTemp( theCPUTemp ) Then
		      // An error occured while reading the temperature
		      Return 4
		      
		    End If
		    
		    // Do we need to do something?
		    If theFanState < kFanFullSpeedIndex And theCPUTemp >= theUpperTemp Then
		      // -- The temperature is raising --
		      App.Log System.LogLevelNotice, "CPU Temperature raised to " + Str( theCPUTemp ) + "."
		      
		      // If the fan is currently stopped, we need to give it a kick to wake it up.
		      If theFanState = kFanOffIndex Then
		        // Set if to full speed for a second
		        App.Log System.LogLevelInformation, "Kick starting the fan..."
		        SetFanSpeed 100
		        App.DoEvents( 1000 )
		        
		      End If
		      
		      // Let's go one step up
		      theFanState = theFanState + 1
		      theUpperTemp = theTemperatures( theFanState )
		      theLowerTemp = theUpperTemp - kTempHysteresis
		      
		      SetFanSpeed theDutyCycles( theFanState )
		      App.Log System.LogLevelSuccess, "Fan set to " + Str( theDutyCycles( theFanState ) ) + "%."
		      
		    Elseif theFanState > kFanOffIndex And theCPUTemp < theLowerTemp Then
		      // -- The temperature has fallen --
		      App.Log System.LogLevelNotice, "CPU Temperature is down to " + Str( theCPUTemp ) + "."
		      
		      // Let's go one step down
		      theFanState = theFanState - 1
		      theUpperTemp = theTemperatures( theFanState )
		      theLowerTemp = theUpperTemp - kTempHysteresis
		      
		      SetFanSpeed theDutyCycles( theFanState )
		      App.Log System.LogLevelSuccess, "Fan set to " + Str( theDutyCycles( theFanState) ) + "%."
		      
		    End If
		    
		    // Yield for a little while
		    App.DoEvents(5000)
		    
		  Loop
		  
		  Exception e As RuntimeException
		    
		    If e IsA EndException Then
		      App.Log System.LogLevelNotice, "EndException caught!"
		      
		    End If
		    
		    Raise e
		    
		End Function
	#tag EndEvent

	#tag Event
		Function UnhandledException(error As RuntimeException) As Boolean
		  App.Log System.LogLevelError, "An exception of type " + error.Type + " was caught.", CurrentMethodName
		  
		  App.Log System.LogLevelError, "--- STACK TRACE ---"
		  
		  For Each element As String In error.Stack
		    
		    App.Log System.LogLevelError, element
		    
		  Next
		  
		  App.Log System.LogLevelError, "--- END OF STACK TRACE ---"
		  
		  
		End Function
	#tag EndEvent


	#tag Method, Flags = &h0
		Sub Log(inLogLevel As Integer, inMessage As String, inMethodName As String = "")
		  
		  // Handle verbose mode
		  If inLogLevel = System.LogLevelInformation And Not App.pVerboseMode Then Return
		  
		  If inMethodName = "" Then
		    System.Log inLogLevel, inMessage
		    
		  Else
		    System.Log inLogLevel, inMethodName + ": " + inMessage
		    
		  End If
		  
		End Sub
	#tag EndMethod

	#tag Method, Flags = &h0
		Function ReadCPUTemp(ByRef outCPUTemperature As Integer) As Boolean
		  
		  // Read the temp
		  pShell.Execute "/usr/bin/vcgencmd measure_temp"
		  
		  // Check for errors
		  If pShell.ErrorCode = 0 Then
		    // No error, read the temp
		    outCPUTemperature = Val( pShell.Result.Replace("temp=", ""))
		    Return True
		    
		  Else
		    // An error occured
		    App.Log System.LogLevelError, "Can't read CPU temperature. Error Code #" + Str( pShell.ErrorCode ), CurrentMethodName
		    App.Log System.LogLevelError, pShell.Result
		    
		    Return False
		    
		  End If
		End Function
	#tag EndMethod

	#tag Method, Flags = &h0
		Sub SetFanSpeed(inDutyCycle As Integer)
		  //-- Sets the fans speed by setting the PWM duty cycle
		  
		  Dim theDutyCycleString As String = Str( inDutyCycle )
		  pShell.Execute "gpio pwm 1 " + theDutyCycleString
		  
		  If pShell.ErrorCode <> 0 Then
		    App.Log System.LogLevelDebug, "Shell error", CurrentMethodName
		    
		    // An error occured while setting the duty cycle
		    App.Log System.LogLevelError, "Can't set the duty cycle to " + theDutyCycleString +  "%. Error code #" + Str( pShell.ErrorCode ), CurrentMethodName
		    App.Log System.LogLevelError, pShell.Result
		    
		  End If
		End Sub
	#tag EndMethod

	#tag Method, Flags = &h0
		Function SetupPWM() As Boolean
		  //-- Setup the PWM mode for GPIO.1 ( BCM GPIO18 or physical pin 12)
		  // This will give a 1 KHz frequency and a range from 0 to 100 for duty cycle
		  
		  pShell.Execute "gpio mode 1 pwm && gpio pwm-ms && gpio pwmr 100 && gpio pwmc 192 && gpio pwm 1 0"
		  
		  // Check for errors
		  If pShell.ErrorCode = 0 Then
		    // No error
		    Return True
		    
		  Else
		    // An error has occurred
		    App.Log System.LogLevelError, "Can't setup PWM. Error code #" + Str( pShell.ErrorCode ), CurrentMethodName
		    App.Log System.LogLevelError, pShell.Result
		    Return False
		    
		  End If
		End Function
	#tag EndMethod


	#tag Property, Flags = &h0
		pShell As Shell
	#tag EndProperty

	#tag Property, Flags = &h0
		pVerboseMode As Boolean
	#tag EndProperty


	#tag ViewBehavior
	#tag EndViewBehavior
End Class
#tag EndClass
