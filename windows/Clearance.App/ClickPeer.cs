using System.Windows;
using System.Windows.Automation.Peers;
using System.Windows.Automation.Provider;

namespace Clearance.App;

/// <summary>
/// Lets screen readers and Windows' own automation press Clearance's drawn
/// buttons like real ones (the build's test run uses this to click through
/// the app the way a person would).
/// </summary>
sealed class ClickPeer : FrameworkElementAutomationPeer, IInvokeProvider
{
    readonly Action action;

    public ClickPeer(FrameworkElement owner, Action action) : base(owner) { this.action = action; }

    protected override AutomationControlType GetAutomationControlTypeCore() => AutomationControlType.Button;
    protected override string GetClassNameCore() => "ClearanceButton";
    protected override bool IsContentElementCore() => true;
    protected override bool IsControlElementCore() => true;

    public override object? GetPattern(PatternInterface pattern) =>
        pattern == PatternInterface.Invoke ? this : base.GetPattern(pattern);

    public void Invoke()
    {
        if (!Owner.IsEnabled) throw new System.Windows.Automation.ElementNotEnabledException();
        Owner.Dispatcher.BeginInvoke(action);
    }
}
