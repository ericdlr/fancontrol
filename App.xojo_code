#tag Class
Protected Class App
Inherits ConsoleApplication
	#tag Event
		Function Run(args() as String) As Integer
		  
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
		  Dim theTemperatures()As Integer = Array( 55, 60, 65, 70, 75 )
		  Dim theFanState As Integer
		  Dim theUpperTemp As Integer = theTemperatures( theFanState )
		  Dim theLowerTemp As Integer = theUpperTemp - kTempHysteresis
		  Dim theCPUTemp As Integer
		  
		  // -- Creating the command shell --
		  pShell = New Shell
		  If pShell Is Nil Then
		    // It can't work without a shell to pilot the PWM
		    Return 1
		    
		  End If
		  
		  // -- Setting up the pwm --
		  If Not SetupPwm Then
		    // An error occurred while setting up the hardware PWM
		    // Without it we can't go any further
		    Return 2
		    
		  End If
		  
		  // -- We are GO for daemonize --
		  #If Not DebugBuild Then
		    If Not App.Daemonize Then
		      // Couldn't daemonize the app
		      // An undaemonized ( is that a word? ) daemon is useless.
		      System.Log( System.LogLevelError, "Could not daemonize the application.")
		      Return 3
		      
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
		      
		      // If the fan is currently stopped, we need to give it a kick to wake it up.
		      If theFanState = kFanOffIndex Then
		        // Set if to full speed for a second
		        SetFanSpeed 100
		        App.DoEvents( 1000 )
		        
		      End If
		      
		      // Let's go one step up
		      theFanState = theFanState + 1
		      theUpperTemp = theTemperatures( theFanState )
		      theLowerTemp = theUpperTemp - kTempHysteresis
		      SetFanSpeed theDutyCycles( theFanState )
		      
		    Elseif theFanState > kFanOffIndex And theCPUTemp < theLowerTemp Then
		      // -- The temperature has fallen --
		      
		      // Let's go one step down
		      theFanState = theFanState - 1
		      theUpperTemp = theTemperatures( theFanState )
		      theLowerTemp = theUpperTemp - kTempHysteresis
		      SetFanSpeed theDutyCycles( theFanState )
		      
		    End If
		    
		    // Yield for a little while
		    App.DoEvents(5000)
		    
		  Loop
		  
		End Function
	#tag EndEvent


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
		    System.Log( System.LogLevelError, CurrentMethodName + ": Can't read CPU temperature. Error Code #" + Str( pShell.ErrorCode ) )
		    System.Log( System.LogLevelError, pShell.Result )
		    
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
		    // An error occured while setting the duty cycle
		    System.Log( System.LogLevelError, CurrentMethodName + ": Can't set the duty cycle to " + theDutyCycleString +  "%. Error code #" + Str( pShell.ErrorCode ) )
		    System.Log( System.LogLevelError, pShell.Result )
		    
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
		    System.Log( System.LogLevelError, CurrentMethodName + ": Can't setup PWM. Error code #" + Str( pShell.ErrorCode ) )
		    System.Log( System.LogLevelError, pShell.Result )
		    Return False
		    
		  End If
		End Function
	#tag EndMethod


	#tag Property, Flags = &h0
		pShell As Shell
	#tag EndProperty


	#tag ViewBehavior
	#tag EndViewBehavior
End Class
#tag EndClass
